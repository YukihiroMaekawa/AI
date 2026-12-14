# frozen_string_literal: true

# Inertia 画面のレスポンスから data-page の JSON を取り出して構造で検証する
# ヘルパー（リクエストスペック専用、rails_helper で include している）。
#
# response.body の部分文字列包含で検証すると、文字列が props の別の場所に
# 出ていても通ってしまう（例: 絞り込み条件の反響や選択肢ラベル）。props を
# パースしてキー・値を直接 assert することで、どの項目の検証かも明確になる。
#
# 使い方:
#   get orders_path
#   expect(inertia_component).to eq("orders/index")
#   expect(inertia_props.fetch("filters")).to include("status" => "shipped")
#   expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-002])
module InertiaProps
  # data-page スクリプトタグの開始位置。属性の並びは inertia_rails の出力形式
  # （<script data-page="app" type="application/json">{...}</script>）に合わせる
  PAGE_SCRIPT = %r{<script data-page="app" type="application/json">}

  # data-page の JSON 全体（component / props / url 等）をハッシュで返す。
  # Inertia 画面でないレスポンス（リダイレクト・CSV・PDF 等）では例外にする
  # （検証対象を取り違えたまま部分文字列で通してしまう事故を防ぐため）
  def inertia_page
    return @inertia_page if @inertia_body == response.body

    @inertia_body = response.body
    @inertia_page = parse_inertia_page(response.body)
  end

  def inertia_component
    inertia_page.fetch("component")
  end

  def inertia_props
    inertia_page.fetch("props")
  end

  # redirect の notice / alert は props ではなく page の flash に入る。
  # AppLayout がこれを表示するので、文言が届いていることをここで固定する
  def inertia_flash
    inertia_page.fetch("flash", {})
  end

  # 一覧系 props（ハッシュの配列）から指定フィールドの値だけを並び順どおりに
  # 取り出す。絞り込み結果の検証で「対象行だけが残っていること」を固定する用
  def inertia_prop_values(prop, field)
    inertia_props.fetch(prop).map { |row| row.fetch(field) }
  end

  private

  def parse_inertia_page(body)
    script = body.match(PAGE_SCRIPT)
    raise ArgumentError, "Inertia の data-page が見つかりません（画面レスポンスですか？）" unless script

    JSON.parse(extract_json_object(body, script.end(0)))
  end

  # 文字列リテラル内の波括弧・引用符に惑わされず、JSON オブジェクト1個分を
  # 切り出す（props の値に "}" や "</script>" 相当の文字列が入っても壊れない）
  def extract_json_object(body, start)
    state = { depth: 0, in_string: false, escaped: false }

    body[start..].each_char.with_index do |char, offset|
      return body[start, offset + 1] if scan_json_char(state, char)
    end

    raise ArgumentError, "Inertia の data-page JSON が途中で終わっています"
  end

  # 1文字分の走査状態を進める。オブジェクトが閉じたら true を返す
  def scan_json_char(state, char)
    return scan_string_char(state, char) if state[:in_string]

    case char
    when '"' then state[:in_string] = true
    when "{" then state[:depth] += 1
    when "}" then state[:depth] -= 1
    end
    char == "}" && state[:depth].zero?
  end

  def scan_string_char(state, char)
    if state[:escaped]
      state[:escaped] = false
    elsif char == "\\"
      state[:escaped] = true
    elsif char == '"'
      state[:in_string] = false
    end
    false
  end
end
