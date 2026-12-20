# frozen_string_literal: true

class DriverWorkBreak < ApplicationRecord
  belongs_to :driver_work_session

  validates :started_at, presence: true
  validate :end_time_follows_start

  private

  def end_time_follows_start
    return if ended_at.blank? || started_at.blank? || ended_at >= started_at

    errors.add(:ended_at, "は開始時刻以降を指定してください")
  end
end
