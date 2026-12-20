# frozen_string_literal: true

module DriverWorkSessions
  class InspectionSubmission
    class InvalidSubmission < StandardError; end

    def self.call(driver_session:, results:)
      new(driver_session:, results:).call
    end

    def initialize(driver_session:, results:)
      @driver_session = driver_session
      @results = results
    end

    def call
      work_session = DriverWorkSession.find_by(driver: driver_session.driver, ended_at: nil)
      raise InvalidSubmission, "勤務中の記録がありません" unless work_session

      work_session.with_lock do
        raise InvalidSubmission, "点検結果は登録済みです" if work_session.vehicle_inspection

        items = VehicleInspectionItem.active_ordered.to_a
        raise InvalidSubmission, "点検項目がありません" if items.empty?

        normalized_results = normalize_results(items)
        inspection = work_session.create_vehicle_inspection!(checked_at: Time.current)
        normalized_results.each do |item, passed, note|
          inspection.vehicle_inspection_results.create!(
            vehicle_inspection_item: item,
            item_name: item.name,
            passed: passed,
            note: note
          )
        end
        inspection
      end
    end

    private

    attr_reader :driver_session, :results

    def normalize_results(items)
      submitted = Array(results).map do |result|
        attributes = if result.respond_to?(:permit)
                       result.permit(:item_id, :passed, :note).to_h.with_indifferent_access
        else
                       result.to_h.with_indifferent_access
        end
        item = items.find { |candidate| candidate.id == Integer(attributes[:item_id]) }
        passed = attributes[:passed]
        raise InvalidSubmission, "点検項目の入力内容を確認してください" unless
          item && [ true, false, "true", "false" ].include?(passed)

        [ item, ActiveModel::Type::Boolean.new.cast(passed), attributes[:note].to_s.presence ]
      end
      raise InvalidSubmission, "すべての点検項目を入力してください" unless
        submitted.map { |item, _passed, _note| item.id }.sort == items.map(&:id).sort

      submitted
    rescue ArgumentError, TypeError, NoMethodError
      raise InvalidSubmission, "点検項目の入力内容を確認してください"
    end
  end
end
