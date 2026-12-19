# frozen_string_literal: true

# AIエージェントの定期点検。APIキーが未設定なら何も作らない。
class AiAgentMonitorJob < ApplicationJob
  queue_as :default

  class_attribute :monitor_class, default: AiAgent::Monitor

  def perform
    return unless AiAssistant::GeminiClient.enabled?

    AuditContext.set(channel: "batch", feature: "ai_agent_requests", action: "create") do
      self.class.monitor_class.call
    end
  end
end
