# frozen_string_literal: true

module Api
  module V1
    # マスターAPIの共通CRUD骨格。
    # 一覧・登録・詳細・更新・削除の流れ（コードで引く、コードは更新不可、
    # 検証失敗は422、削除ガード抵触は409）はマスター間で同じためここに
    # 一本化し、各コントローラは対象モデル・シリアライザー・一覧キー・
    # 表示名・許可する属性だけを宣言する。
    # 親配下のスコープ、コード解決を伴う属性、一覧だけの集計など、
    # マスター固有の差分は master_scope / build_master_record /
    # master_attributes / serialize_master_records の上書きで表す。
    module MasterCrud
      extend ActiveSupport::Concern

      class_methods do
        attr_reader :master_model, :master_serializer, :master_collection_key,
                    :master_label, :master_permitted_attributes

        def api_master_crud(model, serializer:, collection_key:, label:, permitted:)
          @master_model = model
          @master_serializer = serializer
          @master_collection_key = collection_key
          @master_label = label
          @master_permitted_attributes = permitted
          before_action :set_master_record, only: %i[show update destroy]
        end
      end

      def index
        records, pagination = paginate(master_scope)
        render json: { self.class.master_collection_key => serialize_master_records(records),
                       pagination: pagination }
      end

      def create
        attributes, errors = master_attributes
        return render_unprocessable(errors) if errors.any?

        record = build_master_record(attributes)
        if record.save
          render json: serialize_master_record(record), status: :created
        else
          render_unprocessable(model_errors(record))
        end
      end

      def show
        render json: serialize_master_record(@master_record)
      end

      # 送られた項目だけを更新する。コードは変更不可（ボディの値は無視する）。
      def update
        attributes, errors = master_attributes
        return render_unprocessable(errors) if errors.any?

        if @master_record.update(attributes.except(:code))
          render json: serialize_master_record(@master_record)
        else
          render_unprocessable(model_errors(@master_record))
        end
      end

      # 物理削除。使用中のマスターはモデル側のガードで失敗し、理由を409で返す。
      def destroy
        if @master_record.destroy
          render json: serialize_master_record(@master_record)
        else
          render_conflict_errors(model_errors(@master_record))
        end
      end

      private

      def set_master_record
        @master_record = master_scope.find_by(code: params[:code])
        return if @master_record

        label = self.class.master_label
        render_not_found("#{label}コード #{params[:code]} の#{label}が見つかりません")
      end

      # 一覧とコード解決の対象範囲。親配下のマスターや関連を先読みする
      # マスターは上書きする。
      def master_scope
        self.class.master_model.ordered
      end

      def build_master_record(attributes)
        self.class.master_model.new(attributes)
      end

      # 戻り値は [属性, エラー文字列の配列]。コード指定の関連解決など、
      # 保存前に弾く検証があるマスターは上書きする。
      def master_attributes
        [ params.permit(*self.class.master_permitted_attributes), [] ]
      end

      def serialize_master_records(records)
        records.map { |record| serialize_master_record(record) }
      end

      def serialize_master_record(record)
        self.class.master_serializer.new(record).as_json
      end
    end
  end
end
