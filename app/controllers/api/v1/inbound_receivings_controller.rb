# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の入庫確定・入庫取消API。識別子は入庫予定番号、
    # 棚はロケーションコード＋棚コード（入庫予定の倉庫配下で一意）で指定する。
    # 業務処理は画面側と共通で、既存の InboundReceiver を使う
    # （全明細一括・トランザクション・取消ガードも画面と同じ）。
    class InboundReceivingsController < BaseController
      # ネストしたルートのため、入庫予定番号は inbound_schedule_schedule_number で渡ってくる
      before_action -> { set_inbound_schedule_by_number(:inbound_schedule_schedule_number) }

      # POST /api/v1/inbound_schedules/:schedule_number/receiving
      # ボディ: { "lines": [{ "product_code": "SKU-001",
      #                       "location_code": "A001", "shelf_code": "001" }, ...] }
      # 全明細分の棚指定が必須（部分入庫はしない）。
      def create
        return render_create_conflict unless @schedule.pending?

        shelf_ids, errors = resolve_shelf_assignments
        return render_unprocessable(errors) if errors.any?

        InboundReceiver.new(@schedule).receive!(shelf_ids)
        render json: InboundScheduleSerializer.new(@schedule.reload).as_json, status: :created
      rescue InboundReceiver::InvalidStatus => e
        render_conflict_errors([ e.message ])
      rescue InboundReceiver::ShelfNotSpecified, InboundReceiver::ShelfOutOfWarehouse => e
        render_unprocessable([ e.message ])
      end

      # DELETE /api/v1/inbound_schedules/:schedule_number/receiving
      # 入庫を取り消して入庫予定を「予定」に戻す。在庫が使われていて
      # 取り消せない場合は、明細ごとの理由を 422 で返す。
      def destroy
        return render_destroy_conflict unless @schedule.received?

        InboundReceiver.new(@schedule).cancel!
        render json: InboundScheduleSerializer.new(@schedule.reload).as_json
      rescue InboundReceiver::InvalidStatus => e
        render_conflict_errors([ e.message ])
      rescue InboundReceiver::CancellationBlocked => e
        render_unprocessable(e.reasons)
      end

      private

      # 明細ごとの棚指定を { 明細ID => 棚ID } に解決する。
      # 棚は入庫予定の倉庫配下からロケーションコード＋棚コードで探すため、
      # 別倉庫の棚は「存在しない」として 422 になる。
      # 戻り値は [棚指定, エラー文字列の配列]。
      def resolve_shelf_assignments
        entries = assignment_entries
        errors = []
        shelf_ids = {}
        @schedule.inbound_schedule_lines.each do |line|
          entry = entries[line.product.code]
          if entry.nil?
            errors << "lines: 商品コード「#{line.product.code}」の入庫先の棚が指定されていません"
            next
          end

          shelf = find_shelf(entry)
          if shelf
            shelf_ids[line.id] = shelf.id
          else
            errors << shelf_error(entry)
          end
        end
        errors += unknown_product_errors(entries)
        [ shelf_ids, errors ]
      end

      # リクエストの lines を { 商品コード => [行番号, 項目] } にする。
      # 同じ商品コードが複数行ある場合は先の行を優先する
      # （明細は商品単位で一意なので、棚の指定先は1つに定まる）。
      def assignment_entries
        raw_lines = params.permit(lines: [ :product_code, :location_code, :shelf_code ])[:lines] || []
        entries = {}
        Array(raw_lines).each_with_index do |line, index|
          code = line[:product_code].to_s.strip
          entries[code] = [ index, line ] unless entries.key?(code)
        end
        entries
      end

      def find_shelf(entry)
        _index, line = entry
        location = @schedule.warehouse.locations.find_by(code: line[:location_code].to_s.strip)
        location&.shelves&.find_by(code: line[:shelf_code].to_s.strip)
      end

      def shelf_error(entry)
        index, line = entry
        "lines[#{index}].shelf_code: 棚（ロケーションコード「#{line[:location_code]}」・" \
          "棚コード「#{line[:shelf_code]}」）が入庫予定の倉庫に存在しません"
      end

      # 入庫予定明細にない商品コードの指定をエラーにする
      def unknown_product_errors(entries)
        known_codes = @schedule.inbound_schedule_lines.map { |line| line.product.code }
        entries.filter_map do |code, (index, _line)|
          next if known_codes.include?(code)

          "lines[#{index}].product_code: 入庫予定明細にない商品コード「#{code}」です"
        end
      end

      def render_create_conflict
        render_conflict_errors([ "入庫予定 #{@schedule.schedule_number} は既に入庫済みです" ])
      end

      def render_destroy_conflict
        render_conflict_errors([ "入庫予定 #{@schedule.schedule_number} は入庫済みではありません" ])
      end
    end
  end
end
