# frozen_string_literal: true

require "ipaddr"
require "resolv"
require "uri"

# Webhook 送信先 URL の SSRF 対策。
#
# 登録時（Webhook のバリデーション）と送信時（Webhooks::HttpClient）の両方で、
# 送信先ホストが内部アドレス（プライベートIP・ループバック・リンクローカル等）
# に解決される場合は拒否する。送信時は検査した IP アドレスそのものへ接続させる
# ことで、検査後に DNS 応答が差し替わる DNS rebinding も防ぐ。
#
# 開発時に localhost の受け口へ送りたい場合は、環境変数
# WEBHOOK_ALLOW_PRIVATE_URLS=true で内部アドレスを許可できる（既定は不許可）。
#
# 名前解決は resolver として注入でき、テストでは実 DNS を引かずに検証できる。
# Rails に依存しない純粋ロジックのため spec/unit に置く（開発ルール12）。
class Webhooks::UrlGuard
  # 送信を中止すべき場合に送出する。Webhooks::Sender が捕捉して失敗として記録する。
  class BlockedError < StandardError; end

  ALLOW_PRIVATE_ENV = "WEBHOOK_ALLOW_PRIVATE_URLS"

  # 送信先として認めないアドレス範囲（RFC 6890 等の特殊用途アドレス）。
  # メタデータエンドポイント 169.254.169.254 はリンクローカルに含まれる。
  BLOCKED_RANGES = [
    # IPv4
    "0.0.0.0/8",        # このホスト / 未指定
    "10.0.0.0/8",       # プライベート
    "100.64.0.0/10",    # CGNAT 共有アドレス
    "127.0.0.0/8",      # ループバック
    "169.254.0.0/16",   # リンクローカル
    "172.16.0.0/12",    # プライベート
    "192.0.0.0/24",     # IETF プロトコル割り当て
    "192.0.2.0/24",     # TEST-NET-1（ドキュメント用）
    "192.88.99.0/24",   # 6to4 リレー（廃止）
    "192.168.0.0/16",   # プライベート
    "198.18.0.0/15",    # ベンチマーク用
    "198.51.100.0/24",  # TEST-NET-2（ドキュメント用）
    "203.0.113.0/24",   # TEST-NET-3（ドキュメント用）
    "224.0.0.0/4",      # マルチキャスト
    "240.0.0.0/4",      # 予約済み（255.255.255.255 を含む）
    # IPv6
    "::/128",           # 未指定
    "::1/128",          # ループバック
    "64:ff9b::/96",     # NAT64（埋め込んだ IPv4 へ中継され得る）
    "100::/64",         # 破棄用
    "2001::/32",        # Teredo（同上）
    "2001:db8::/32",    # ドキュメント用
    "2002::/16",        # 6to4（同上）
    "fc00::/7",         # ユニークローカル
    "fe80::/10",        # リンクローカル
    "ff00::/8"          # マルチキャスト
  ].map { |range| IPAddr.new(range) }.freeze

  # 名前解決のタイムアウト（秒）。登録画面を長く待たせないため短めにする。
  RESOLVE_TIMEOUT_SECONDS = 2

  def initialize(resolver: nil, allow_private: nil)
    @resolver = resolver || method(:resolve_addresses)
    @allow_private = allow_private.nil? ? ENV[ALLOW_PRIVATE_ENV] == "true" : allow_private
  end

  # 登録してよい URL かを判定し、駄目な場合は理由（バリデーションメッセージ）を返す。
  # 名前解決できないホストは、送信時の検査で止まるため登録自体は許可する
  # （DNS がまだ用意されていない受け口を先に登録する使い方を妨げない）。
  def registration_block_reason(url)
    host = extract_host(url)
    return "のホストが読み取れません" if host.nil?
    return nil if @allow_private
    return private_address_reason if local_hostname?(host)

    addresses = literal_addresses(host) || safe_resolve(host)
    return nil if addresses.nil? || addresses.empty?
    return private_address_reason if addresses.any? { |address| blocked_address?(address) }

    nil
  end

  # 送信先として検査済みの IP アドレスを返す。呼び出し側はホスト名ではなく
  # この IP へ接続すること（検査と接続で解決結果が変わる余地をなくすため）。
  # 内部アドレスに解決される場合と、名前解決できない場合は BlockedError。
  def delivery_ip!(url)
    host = extract_host(url)
    raise BlockedError, "送信先URLのホストが読み取れません: #{url}" if host.nil?
    if !@allow_private && local_hostname?(host)
      raise BlockedError, "送信先が内部アドレスのため送信を中止しました: #{host}"
    end

    addresses = literal_addresses(host) || safe_resolve(host)
    if addresses.nil? || addresses.empty?
      raise BlockedError, "送信先ホストを名前解決できませんでした: #{host}"
    end
    if !@allow_private && addresses.any? { |address| blocked_address?(address) }
      raise BlockedError, "送信先が内部アドレスのため送信を中止しました: #{host}"
    end

    # IPv6 が使えない環境でも届くよう IPv4 を優先する
    addresses.min_by { |address| address.ipv4? ? 0 : 1 }.to_s
  end

  private

  def private_address_reason
    "は内部アドレス（プライベートIP等）を指すため登録できません"
  end

  # URL からホスト名を取り出す。末尾ドットは正規化して落とす。
  def extract_host(url)
    host = URI.parse(url.to_s).hostname
    return nil if host.nil? || host.empty?

    host.sub(/\.\z/, "")
  rescue URI::InvalidURIError
    nil
  end

  # localhost 系の名前は DNS の応答によらず内部アドレスとして扱う
  def local_hostname?(host)
    normalized = host.downcase
    normalized == "localhost" || normalized.end_with?(".localhost")
  end

  # ホストが IP リテラル（数値表記の IPv4 を含む）ならそのアドレス一覧を、
  # ホスト名なら nil を返す。
  def literal_addresses(host)
    ip = parse_ip_literal(host) || parse_numeric_ipv4(host)
    ip && [ ip ]
  end

  def parse_ip_literal(host)
    IPAddr.new(host.sub(/%.*\z/, ""))
  rescue IPAddr::InvalidAddressError
    nil
  end

  # inet_aton 形式の数値表記（2130706433 / 0x7f000001 / 0177.0.0.1 / 127.1 等）。
  # 名前解決では引けなくても接続時には 127.0.0.1 等として解釈されるため、
  # ここで IPv4 アドレスへ変換して検査する。
  def parse_numeric_ipv4(host)
    parts = host.split(".")
    return nil if parts.empty? || parts.size > 4
    return nil unless parts.all? { |part| numeric_part?(part) }

    values = parts.map { |part| parse_numeric_part(part) }
    bytes = expand_numeric_ipv4(values)
    bytes && IPAddr.new(bytes.join("."))
  end

  def numeric_part?(part)
    part.match?(/\A0[xX][0-9a-fA-F]+\z/) || part.match?(/\A[0-9]+\z/)
  end

  def parse_numeric_part(part)
    if part.match?(/\A0[xX]/)
      part.to_i(16)
    elsif part.length > 1 && part.start_with?("0")
      part.to_i(8)
    else
      part.to_i(10)
    end
  end

  # inet_aton の規則で各部の上限を確かめながら 4 バイトへ展開する。
  # 範囲外の数値表記（999.1.1.1 等）は接続先として成立せず名前解決も
  # できないため、ホスト名として扱い送信時の検査で止める。
  def expand_numeric_ipv4(values)
    head = values[0...-1]
    return nil if head.any? { |value| value > 255 }

    last_max = (256**(5 - values.size)) - 1
    return nil if values.last > last_max

    tail = []
    rest = values.last
    (4 - head.size).times do
      tail.unshift(rest % 256)
      rest /= 256
    end
    head + tail
  end

  def blocked_address?(address)
    # IPv4 射影 IPv6（::ffff:127.0.0.1 等）は埋め込まれた IPv4 で判定する
    target = address.ipv4_mapped? ? address.native : address
    BLOCKED_RANGES.any? { |range| range.include?(target) }
  end

  # 名前解決の失敗（DNS 不通・タイムアウト含む）は nil として扱い、
  # 登録時は許可・送信時は中止という呼び出し側の判断に委ねる。
  def safe_resolve(host)
    Array(@resolver.call(host)).filter_map { |address| parse_ip_literal(address.to_s) }
  rescue StandardError
    nil
  end

  def resolve_addresses(host)
    dns = Resolv::DNS.new
    dns.timeouts = RESOLVE_TIMEOUT_SECONDS
    Resolv.new([ Resolv::Hosts.new, dns ]).getaddresses(host)
  end
end
