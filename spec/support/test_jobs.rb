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

  # run_batch の実行回数を数えるジョブ（同時実行で二重に走らないかの確認用）。
  # 少し待ってから完了することで、後発ジョブとの競合を確実に起こす
  class CountingJob < ApplicationJob
    @mutex = Mutex.new
    @run_count = 0

    class << self
      def reset!
        @mutex.synchronize { @run_count = 0 }
      end

      def run_count
        @mutex.synchronize { @run_count }
      end

      def count_run!
        @mutex.synchronize { @run_count += 1 }
      end
    end

    def run_batch(batch)
      self.class.count_run!
      sleep 0.2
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
