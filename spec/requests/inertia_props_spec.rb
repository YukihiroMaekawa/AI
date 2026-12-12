# frozen_string_literal: true

require "rails_helper"

# spec/support/inertia_props.rb のヘルパー自体の検証。
# 部分文字列包含の置き換え先になるため、取り出しの正確さと
# 「Inertia 画面でないレスポンスでは例外になること」を固定する
RSpec.describe "Inertia props helper" do
  it "extracts component and props from an Inertia page" do
    get orders_path

    expect(inertia_component).to eq("orders/index")
    expect(inertia_props.fetch("orders")).to be_an(Array)
    expect(inertia_prop_values("orders", "order_number")).to include("ORD-2026-001")
  end

  it "reflects the latest response when called after another request" do
    get orders_path, params: { status: "shipped" }
    expect(inertia_prop_values("orders", "order_number")).to eq(%w[ORD-2026-002])

    get orders_path, params: { status: "pending" }
    expect(inertia_prop_values("orders", "order_number")).not_to include("ORD-2026-002")
  end

  it "raises for a non-Inertia response instead of silently passing" do
    get export_stock_days_report_path

    expect { inertia_props }.to raise_error(ArgumentError, /data-page/)
  end

  it "parses props whose string values contain braces and quotes" do
    page = {
      "component" => "dummy/index",
      "props" => { "label" => '波括弧 } と "引用符" と </script> を含む' },
      "url" => "/dummy"
    }
    body = %(<script data-page="app" type="application/json">#{JSON.generate(page)}</script>)
    allow(self).to receive(:response).and_return(instance_double(ActionDispatch::TestResponse, body: body))

    expect(inertia_component).to eq("dummy/index")
    expect(inertia_props.fetch("label")).to eq('波括弧 } と "引用符" と </script> を含む')
  end
end
