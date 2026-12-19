# frozen_string_literal: true

# AI異常検知の説明側。検知と集計は AnomalyDetector で確定させ、
# Gemini には集計JSONをもとに原因候補の説明だけを任せて
# AiAnomalyExplanation に保存する。同じ種類・同じ検知日の説明が
# 既にあれば再生成せず既存を返す。検知されていない種類は
# 説明を作らない。APIキー未設定時は GeminiClient のエラーで
# 止まる（fail-closed）。
class AiAssistant::AnomalyExplainer
  # 検知されていない（または権限が無く見えない）種類を説明しようとした
  class NotDetected < StandardError; end

  SYSTEM_INSTRUCTION = <<~TEXT
    あなたは注文管理システムの運用担当者です。
    入力JSONは、サーバー側で検知した異常（件数の急増）の集計です。
    JSONの数字と内訳だけを根拠に、考えられる原因の候補を日本語で
    簡潔に説明してください。断定は避け「候補」として挙げてください。
    JSONに無い数字・固有名詞・出来事を推測で書かないでください。
    構成は「何が起きているか」「原因の候補」「次に確認すること」とし、
    各見出しの下に箇条書きで根拠となる数字を含めてください。
  TEXT

  def self.call(kind:, user:, client: AiAssistant::GeminiClient.new,
                detector: AiAssistant::AnomalyDetector)
    new(kind: kind, user: user, client: client, detector: detector).call
  end

  def initialize(kind:, user:, client:, detector:)
    @kind = kind
    @user = user
    @client = client
    @detector = detector
  end

  def call
    detected_on = Time.zone.today
    existing = AiAnomalyExplanation.find_by(kind: @kind, detected_on: detected_on)
    return existing if existing

    anomaly = detect!
    AiAnomalyExplanation.create!(
      kind: @kind,
      detected_on: detected_on,
      title: anomaly[:title],
      metrics: anomaly,
      explanation: generate_explanation(anomaly),
      model: @client.model,
      generated_at: Time.current
    )
  rescue ActiveRecord::RecordNotUnique
    # 同時生成で先に保存された説明を返す
    AiAnomalyExplanation.find_by!(kind: @kind, detected_on: detected_on)
  end

  private

  def detect!
    anomaly = @detector.call(user: @user).find { |entry| entry[:kind] == @kind }
    return anomaly if anomaly

    raise NotDetected, "この異常は現在検知されていません"
  end

  def generate_explanation(anomaly)
    response = @client.generate_content(
      contents: [ { role: "user", parts: [ { text: prompt(anomaly) } ] } ],
      system_instruction: SYSTEM_INSTRUCTION,
      tools: []
    )
    explanation = response.dig("candidates", 0, "content", "parts")
                          &.filter_map { |part| part["text"] }
                          &.join("\n")
                          &.strip
    return explanation if explanation.present?

    raise AiAssistant::GeminiClient::Error.new(
      :empty_response, "Gemini から説明文が返りませんでした。時間をおいて再度お試しください"
    )
  end

  def prompt(anomaly)
    <<~TEXT
      次の異常検知の集計JSONをもとに、原因候補を説明してください。

      #{JSON.pretty_generate(anomaly)}
    TEXT
  end
end
