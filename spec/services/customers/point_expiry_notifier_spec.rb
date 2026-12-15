# frozen_string_literal: true

require "rails_helper"

RSpec.describe Customers::PointExpiryNotifier do
  around { |example| travel_to(Time.zone.local(2026, 12, 15, 9, 0, 0)) { example.run } }

  before { ActionMailer::Base.deliveries.clear }

  def create_customer(code:, email: "#{code.downcase}@example.com", balance: 0)
    Customer.create!(code: code, name: "顧客#{code}", email: email,
                     point_balance: balance)
  end

  def create_lot(customer, expires_on:, remaining: 100)
    customer.point_lots.create!(source_kind: "earned", granted_points: remaining,
                                remaining_points: remaining, expires_on: expires_on)
  end

  it "notifies 30 days and 7 days before expiry, and only on those days" do
    customer = create_customer(code: "CUS-N30", balance: 300)
    lot30 = create_lot(customer, expires_on: Date.current + 30)
    lot7 = create_lot(customer, expires_on: Date.current + 7)
    create_lot(customer, expires_on: Date.current + 29)
    create_lot(customer, expires_on: Date.current + 8)

    result = described_class.call

    expect(result).to eq(sent: 2, failed: 0, skipped: 0)
    expect(ActionMailer::Base.deliveries.size).to eq(2)
    expect(PointExpiryNotice.where(point_lot: lot30, notice_days: 30).sole)
      .to be_sent
    expect(PointExpiryNotice.where(point_lot: lot7, notice_days: 7).sole)
      .to be_sent
    expect(PointExpiryNotice.count).to eq(2)
  end

  it "includes the remaining points and expiry date in the mail" do
    customer = create_customer(code: "CUS-MAIL", balance: 120)
    create_lot(customer, expires_on: Date.current + 30, remaining: 120)

    described_class.call

    mail = ActionMailer::Base.deliveries.sole
    expect(mail.to).to eq([ "cus-mail@example.com" ])
    expect(mail.subject).to include("120pt")
    expect(mail.subject).to include((Date.current + 30).to_s)
    expect(mail.text_part.body.decoded).to include("120pt")
  end

  it "does not resend to the same lot for the same timing on rerun" do
    customer = create_customer(code: "CUS-DUP", balance: 100)
    create_lot(customer, expires_on: Date.current + 30)

    expect(described_class.call[:sent]).to eq(1)
    expect(described_class.call).to eq(sent: 0, failed: 0, skipped: 0)
    expect(ActionMailer::Base.deliveries.size).to eq(1)
    expect(PointExpiryNotice.count).to eq(1)
  end

  it "notifies again at the next timing for the same lot" do
    customer = create_customer(code: "CUS-TWICE", balance: 100)
    lot = create_lot(customer, expires_on: Date.current + 30)

    described_class.call
    expect(described_class.call(today: Date.current + 23)[:sent]).to eq(1)

    expect(PointExpiryNotice.where(point_lot: lot).pluck(:notice_days))
      .to contain_exactly(30, 7)
    expect(ActionMailer::Base.deliveries.size).to eq(2)
  end

  it "skips lots with no remaining points and customers without email" do
    used = create_customer(code: "CUS-USED", balance: 0)
    used.point_lots.create!(source_kind: "earned", granted_points: 100,
                            remaining_points: 0, expires_on: Date.current + 30)
    no_email = create_customer(code: "CUS-NOMAIL", email: nil, balance: 100)
    create_lot(no_email, expires_on: Date.current + 30)

    result = described_class.call

    expect(result).to eq(sent: 0, failed: 0, skipped: 1)
    expect(ActionMailer::Base.deliveries).to be_empty
    expect(PointExpiryNotice.count).to eq(0)
  end

  it "records a delivery failure and retries it on the next run" do
    customer = create_customer(code: "CUS-FAIL", balance: 100)
    lot = create_lot(customer, expires_on: Date.current + 30)
    failing_mailer = class_double(CustomerMailer)
    allow(failing_mailer).to receive(:point_expiry_notice)
      .and_raise(StandardError, "smtp down")

    result = described_class.call(mailer: failing_mailer)

    expect(result).to eq(sent: 0, failed: 1, skipped: 0)
    notice = PointExpiryNotice.where(point_lot: lot).sole
    expect(notice).to be_failed
    expect(notice.error_message).to include("smtp down")

    # 翌日の再実行で再試行し、成功したら送信済みになる（重複行は作らない）
    expect(described_class.call(today: Date.current + 1))
      .to eq(sent: 1, failed: 0, skipped: 0)
    expect(notice.reload).to be_sent
    expect(PointExpiryNotice.count).to eq(1)
    expect(ActionMailer::Base.deliveries.size).to eq(1)
  end

  it "skips when a concurrent run already created the notice" do
    customer = create_customer(code: "CUS-RACE", balance: 100)
    create_lot(customer, expires_on: Date.current + 30)
    allow(PointExpiryNotice).to receive(:create!)
      .and_raise(ActiveRecord::RecordNotUnique)

    expect(described_class.call).to eq(sent: 0, failed: 0, skipped: 1)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "does not resend a notice that was already sent by a concurrent run" do
    customer = create_customer(code: "CUS-SENT", balance: 100)
    lot = create_lot(customer, expires_on: Date.current + 5)
    notice = PointExpiryNotice.create!(point_lot: lot, notice_days: 7,
                                       email: customer.email, status: "sent",
                                       sent_at: Time.current)
    allow(PointExpiryNotice).to receive(:failed)
      .and_return(PointExpiryNotice.where(id: notice.id))

    expect(described_class.call).to eq(sent: 0, failed: 0, skipped: 1)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "skips retrying a failed notice when the customer email was removed" do
    customer = create_customer(code: "CUS-GONE", email: nil, balance: 100)
    lot = create_lot(customer, expires_on: Date.current + 5)
    PointExpiryNotice.create!(point_lot: lot, notice_days: 7,
                              email: "gone@example.com", status: "failed")

    expect(described_class.call).to eq(sent: 0, failed: 0, skipped: 1)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "does not retry a failed notice after the lot expired or was used up" do
    customer = create_customer(code: "CUS-LATE", balance: 100)
    expired_lot = create_lot(customer, expires_on: Date.current - 1)
    PointExpiryNotice.create!(point_lot: expired_lot, notice_days: 7,
                              email: customer.email, status: "failed")
    used_lot = customer.point_lots.create!(source_kind: "earned",
                                           granted_points: 100,
                                           remaining_points: 0,
                                           expires_on: Date.current + 5)
    PointExpiryNotice.create!(point_lot: used_lot, notice_days: 7,
                              email: customer.email, status: "failed")

    result = described_class.call

    expect(result[:sent]).to eq(0)
    expect(ActionMailer::Base.deliveries).to be_empty
  end
end
