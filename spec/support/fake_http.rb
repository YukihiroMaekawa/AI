# frozen_string_literal: true

# Net::HTTP の代わりに使うフェイク。設定された値を保持し、
# request で受け取ったリクエストを記録して、固定のレスポンスを返す。
class FakeHttp
  attr_accessor :use_ssl, :open_timeout, :read_timeout, :write_timeout
  attr_reader :requests

  def initialize(response_code)
    @response = Struct.new(:code).new(response_code)
    @requests = []
  end

  def request(request)
    @requests << request
    @response
  end
end
