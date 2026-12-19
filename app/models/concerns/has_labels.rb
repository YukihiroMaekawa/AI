# frozen_string_literal: true

# 「値 => ラベル」形式の定数ハッシュから表示用ラベルを引く定型を共通化する concern。
#
#   has_label :status
#     # => def status_label; STATUSES[status]; end と同じ
#   has_label :feature, fallback: true
#     # => def feature_label; FEATURES[feature] || feature; end と同じ
#   has_label :packing_type, as: :packing
#     # => def packing_label; PACKING_TYPES[packing_type]; end と同じ
#
# あわせて選択肢生成（クラスメソッド）も定義する。
#   has_label :status
#     # => def self.status_options
#     #      STATUSES.map { |value, label| { value: value, label: label } }
#     #    end と同じ
# 選択肢メソッド名は属性名を使う（as: でラベル名を変えても
# packing_type_options のように属性名のまま）。
#
# 定数名は属性名を複数形・大文字化したもの（status => STATUSES）を使う。
# 値の変換や合成を伴うラベル（Order#carrier_label など）は対象外で、
# 各モデルに明示的に書く。
module HasLabels
  extend ActiveSupport::Concern

  class_methods do
    def has_label(attribute, as: attribute, fallback: false)
      constant_name = attribute.to_s.pluralize.upcase

      define_method("#{as}_label") do
        labels = self.class.const_get(constant_name)
        value = public_send(attribute)
        fallback ? labels[value] || value : labels[value]
      end

      define_singleton_method("#{attribute}_options") do
        const_get(constant_name).map { |value, label| { value: value, label: label } }
      end
    end
  end
end
