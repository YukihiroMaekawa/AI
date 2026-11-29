# frozen_string_literal: true

# セレクトボックス用の選択肢リスト生成を共通化する concern。
#
# - labeled_options: ordered スコープの順で { id:, label: } の配列を返す。
#   ラベルに使うメソッドは options_label_method で差し替えできる
#   （デフォルトは #label。棚は #full_label を使う）。
# - hash_options(hash): { "value" => "ラベル" } 形式の定数ハッシュから
#   { value:, label: } の配列を作る（ステータス・区分などの選択肢用）。
module LabeledOptions
  extend ActiveSupport::Concern

  included do
    class_attribute :options_label_method, default: :label
  end

  class_methods do
    def labeled_options
      ordered.map { |record| { id: record.id, label: record.public_send(options_label_method) } }
    end

    def hash_options(hash)
      hash.map { |value, label| { value: value, label: label } }
    end
  end
end
