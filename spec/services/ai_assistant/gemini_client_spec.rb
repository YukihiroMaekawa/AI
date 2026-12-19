# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::GeminiClient do
  around do |example|
    original_key = ENV["GEMINI_API_KEY"]
    original_model = ENV["GEMINI_MODEL"]
    example.run
  ensure
    original_key ? ENV["GEMINI_API_KEY"] = original_key : ENV.delete("GEMINI_API_KEY")
    original_model ? ENV["GEMINI_MODEL"] = original_model : ENV.delete("GEMINI_MODEL")
  end

  def stub_http(code:, body:)
    response = instance_double(Net::HTTPResponse, code: code.to_s, body: body)
    http = instance_double(Net::HTTP)
    allow(http).to receive(:use_ssl=)
    allow(http).to receive(:open_timeout=)
    allow(http).to receive(:read_timeout=)
    allow(http).to receive(:write_timeout=)
    allow(http).to receive(:request).and_return(response)
    allow(Net::HTTP).to receive(:new).and_return(http)
    http
  end

  it "is disabled without an API key and refuses to call" do
    client = described_class.new(api_key: nil)

    expect(client.enabled?).to be(false)
    expect {
      client.generate_content(contents: [], system_instruction: "s", tools: [])
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error| expect(error.kind).to eq(:not_configured) }
  end

  it "class-level enabled? and model reflect the environment" do
    ENV.delete("GEMINI_API_KEY")
    ENV.delete("GEMINI_MODEL")

    expect(described_class.enabled?).to be(false)
    expect(described_class.model).to eq("gemini-3.5-flash-lite")
  end

  it "uses the default model and allows overriding it" do
    expect(described_class.new(api_key: "k").model).to eq("gemini-3.5-flash-lite")
    expect(described_class.new(api_key: "k", model: "gemini-custom").model)
      .to eq("gemini-custom")
  end

  it "posts to generateContent with the API key header and returns parsed JSON" do
    http = stub_http(code: 200, body: JSON.generate(candidates: []))

    result = described_class.new(api_key: "test-key").generate_content(
      contents: [ { role: "user", parts: [ { text: "在庫は？" } ] } ],
      system_instruction: "指示",
      tools: [ { name: "search_stock" } ]
    )

    expect(result).to eq("candidates" => [])
    expect(http).to have_received(:request) do |request|
      expect(request.uri.to_s).to include("gemini-3.5-flash-lite:generateContent")
      expect(request["x-goog-api-key"]).to eq("test-key")
      payload = JSON.parse(request.body)
      expect(payload.dig("systemInstruction", "parts", 0, "text")).to eq("指示")
      expect(payload.dig("tools", 0, "functionDeclarations", 0, "name")).to eq("search_stock")
    end
  end

  it "omits tools when no function declarations are given" do
    http = stub_http(code: 200, body: JSON.generate(candidates: []))

    described_class.new(api_key: "test-key").generate_content(
      contents: [ { role: "user", parts: [ { text: "要約して" } ] } ],
      system_instruction: "指示",
      tools: []
    )

    expect(http).to have_received(:request) do |request|
      expect(JSON.parse(request.body)).not_to have_key("tools")
    end
  end

  it "maps 429 to a rate limit error" do
    stub_http(code: 429, body: JSON.generate(error: { message: "quota" }))

    expect {
      described_class.new(api_key: "test-key")
                     .generate_content(contents: [], system_instruction: "s", tools: [])
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error|
      expect(error.kind).to eq(:rate_limited)
      expect(error.message).to include("利用上限")
    }
  end

  it "maps 403 to a configuration error with the API message" do
    stub_http(code: 403, body: JSON.generate(error: { message: "API key not valid" }))

    expect {
      described_class.new(api_key: "bad-key")
                     .generate_content(contents: [], system_instruction: "s", tools: [])
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error|
      expect(error.kind).to eq(:invalid_request)
      expect(error.message).to include("API key not valid")
    }
  end

  it "maps timeouts to a timeout error" do
    http = stub_http(code: 200, body: "{}")
    allow(http).to receive(:request).and_raise(Net::ReadTimeout)

    expect {
      described_class.new(api_key: "test-key")
                     .generate_content(contents: [], system_instruction: "s", tools: [])
    }.to raise_error(AiAssistant::GeminiClient::Error) { |error| expect(error.kind).to eq(:timeout) }
  end
end
