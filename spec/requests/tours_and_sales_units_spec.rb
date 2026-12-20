# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Tours and sales units" do
  it "creates tours and their sales units with screen-scoped audit logs" do
    expect {
      post tours_path, params: { tour: { code: "TOUR-NEW", name: "新しいツアー" } }
    }.to change(Tour, :count).by(1)
    expect(response).to redirect_to(tours_path)
    expect(AuditLog.where(feature: "tours", action: "created").last.subject_label)
      .to include("TOUR-NEW")

    tour = Tour.find_by!(code: "TOUR-NEW")
    expect {
      post sales_units_path, params: {
        sales_unit: { tour_id: tour.id, code: "FC", name: "ファンクラブ先行" }
      }
    }.to change(SalesUnit, :count).by(1)
    expect(response).to redirect_to(sales_units_path)
    sales_unit = SalesUnit.find_by!(tour: tour, code: "FC")
    expect(sales_unit.product_plan_code).to eq("TOUR-NEW-FC")
    expect(AuditLog.where(feature: "sales_units", action: "created").last.subject_label)
      .to include("FC")
  end

  it "lists sales units with their tour and prevents deleting a referenced tour" do
    get sales_units_path

    expect(response).to have_http_status(:success)
    expect(response.body).to include("夏のフェス", "FC")

    expect {
      delete tour_path(tours(:summer_festival))
    }.not_to change(Tour, :count)
    expect(response).to redirect_to(tours_path)
  end
end
