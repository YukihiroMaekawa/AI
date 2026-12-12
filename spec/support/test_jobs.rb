# frozen_string_literal: true

# BatchJob concern の契約を検証するためのテスト用ジョブ。
# describe 内でクラス定義するとトップレベル定数を汚染するため、ここに集約する。
module TestJobs
  # run_batch が完了処理まで行う正常系ジョブ
  class FinishingJob < ApplicationJob
    def run_batch(batch)
      batch.finish!(success_count: 1, failure_count: 0, details: [])
    end
  end

  # run_batch の途中で想定外の例外を上げるジョブ
  class ExplodingJob < ApplicationJob
    def run_batch(_batch)
      raise "kaboom"
    end
  end
end
