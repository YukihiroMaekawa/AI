class ApplicationJob < ActiveJob::Base
  # バッチ処理ジョブの共通の外枠（BatchRun の開始・失敗記録）を提供する
  include BatchJob

  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
