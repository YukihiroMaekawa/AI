# frozen_string_literal: true

require "rails_helper"

# 監査ログの対応表（機能キー・操作ラベル・対象ラベル）の網羅を担保する。
# 対応表に欠落があると、バッチ経由の変更行は機能キーが nil になって
# 検証失敗が握り潰され、記録自体が落ちる（実際に起きた）。
# モデル・コントローラ・アクションを追加したら対応表への追加も必須。
RSpec.describe "audit log coverage" do
  # 監査ログ画面自身は自己参照回避のため記録対象外（AuditLogging 参照）
  def excluded_controllers
    %w[audit_logs]
  end

  # フレームワーク・gem 由来のルート
  def framework_prefixes
    %w[rails/ action_mailbox active_storage good_job inertia_rails turbo]
  end

  def audit_loggable_models
    Rails.application.eager_load!
    ApplicationRecord.descendants.select { |model| model.include?(AuditLoggable) }
  end

  def routed_controllers_and_actions
    Rails.application.routes.routes.filter_map { |route|
      controller = route.defaults[:controller]
      action = route.defaults[:action]
      [ controller, action ] if controller && action
    }.reject { |controller, _|
      framework_prefixes.any? { |prefix| controller.start_with?(prefix) }
    }.uniq
  end

  it "every AuditLoggable model has a feature key in FEATURES" do
    missing = audit_loggable_models.map(&:name) - AuditLoggable::FEATURE_BY_MODEL.keys
    expect(missing).to be_empty

    unknown = AuditLoggable::FEATURE_BY_MODEL.values - AuditLog::FEATURES.keys
    expect(unknown).to be_empty
  end

  it "FEATURE_BY_MODEL has no stale entries" do
    stale = AuditLoggable::FEATURE_BY_MODEL.keys - audit_loggable_models.map(&:name)
    expect(stale).to be_empty
  end

  it "every routed controller has a feature key in FEATURES" do
    # AuditLogging#audit_feature と同じく api/v1/ 接頭辞を除いて引く
    controllers = routed_controllers_and_actions.map(&:first).uniq
                  .map { |controller| controller.sub(%r{\Aapi/v1/}, "") }.uniq
    missing = controllers - excluded_controllers -
              AuditLogging::FEATURE_BY_CONTROLLER.keys
    expect(missing).to be_empty

    unknown = AuditLogging::FEATURE_BY_CONTROLLER.values - AuditLog::FEATURES.keys
    expect(unknown).to be_empty
  end

  it "every routed action has a label in ACTIONS" do
    actions = routed_controllers_and_actions
              .reject { |controller, _| excluded_controllers.include?(controller) }
              .map(&:last).uniq
    missing = actions - AuditLog::ACTIONS.keys
    expect(missing).to be_empty
  end

  it "subject_label_for covers every AuditLoggable model" do
    missing = audit_loggable_models.select { |model|
      begin
        AuditLog.subject_label_for(model.new(id: 1)).nil?
      rescue NoMethodError
        # ラベル生成が関連レコードを辿るモデルは、空のインスタンスでは
        # 例外になるが、対応する分岐自体は存在する
        false
      end
    }
    expect(missing).to be_empty
  end

  # 実害の再現防止: バッチ文脈で作られる欠品シミュレーション実行が
  # 機能キー付きで記録されること（対応表の欠落で記録が落ちていた）
  it "records a shortage simulation run created in a batch context" do
    batch = BatchRun.create!(kind: "shortage_simulation", status: "processing")
    run = nil
    AuditContext.set(channel: "batch", action: "execute") do
      run = ShortageSimulationRun.create!(
        batch_run: batch, trigger: "auto", executed_at: Time.current
      )
    end

    log = AuditLog.find_by(subject_type: "ShortageSimulationRun", subject_id: run.id)
    expect(log).to be_present
    expect(log.feature).to eq("shortage_simulations")
    expect(log.subject_label).to eq("欠品シミュレーション ##{run.id}")
  end
end
