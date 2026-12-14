# frozen_string_literal: true

namespace :serializer_types do
  desc "画面用シリアライザからフロントエンドの TypeScript 型を生成する"
  task :generate do
    require_relative "../serializer_types/generator"
    path = SerializerTypes::Generator.new(Rails.root.to_s).write!
    puts "生成しました: #{path}"
  end
end
