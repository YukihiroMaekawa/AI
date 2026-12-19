# frozen_string_literal: true

require "pathname"

# 入金CSVの保存先専用クライアント。GCSとの通信はこのクラスに閉じ、
# PAYMENT_IMPORT_LOCAL_DIR があれば同じインターフェースでローカル確認する。
class Payments::ImportStorageClient
  FileEntry = Data.define(:object_key, :payment_method)

  class NotConfigured < StandardError; end

  def self.enabled?
    new.enabled?
  end

  def initialize(project_id: ENV["GCS_PROJECT"], bucket_name: ENV["GCS_BUCKET"],
                 credentials_path: ENV["GOOGLE_APPLICATION_CREDENTIALS"],
                 local_dir: ENV["PAYMENT_IMPORT_LOCAL_DIR"])
    @project_id = project_id
    @bucket_name = bucket_name
    @credentials_path = credentials_path
    @local_dir = local_dir
  end

  def enabled?
    return Dir.exist?(@local_dir) if @local_dir.present?

    @project_id.present? && @bucket_name.present? &&
      @credentials_path.present? && File.file?(@credentials_path)
  end

  def files
    ensure_enabled!
    return local_files if @local_dir.present?

    storage.files(@bucket_name).filter_map do |file|
      file_entry(file.name)
    end
  end

  def read(object_key)
    ensure_enabled!
    return read_local(object_key) if @local_dir.present?

    file = storage.file(@bucket_name, object_key)
    raise IOError, "GCS上にファイルがありません: #{object_key}" unless file

    file.download.string
  end

  private

  def ensure_enabled!
    return if enabled?

    raise NotConfigured,
          "入金データ取り込みは無効です。GCS接続設定またはPAYMENT_IMPORT_LOCAL_DIRを確認してください"
  end

  def storage
    @storage ||= Google::Cloud::Storage.new(
      project_id: @project_id,
      credentials: @credentials_path
    )
  end

  def local_files
    Dir.glob(File.join(@local_dir, "*", "*.csv")).sort.filter_map do |path|
      file_entry(Pathname.new(path).relative_path_from(Pathname.new(@local_dir)).to_s)
    end
  end

  def read_local(object_key)
    relative_path = Pathname.new(object_key)
    if relative_path.absolute? || relative_path.each_filename.any? { |part| part == ".." }
      raise ArgumentError, "入金CSVのパスが不正です"
    end

    root = File.realpath(@local_dir)
    path = File.realpath(File.join(root, relative_path))
    raise ArgumentError, "入金CSVのパスが不正です" unless path.start_with?("#{root}/")

    File.read(path)
  end

  def file_entry(object_key)
    match = %r{\A([^/]+)/[^/]+\.csv\z}i.match(object_key)
    return unless match

    payment_method = match[1]
    return unless PaymentReceipt::PAYMENT_METHODS.key?(payment_method)

    FileEntry.new(object_key:, payment_method:)
  end
end
