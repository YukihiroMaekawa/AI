# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Truck terminal messaging", type: :request do
  let(:truck) do
    Truck.create!(
      vehicle_number: "MSG-001", registration_number: "品川 500 あ 1113",
      vehicle_type: "2t", capacity: 2000, warehouse: warehouses(:main),
      status: "active", inspection_due_on: Date.current + 1.year
    )
  end
  let(:terminal) do
    VehicleTerminal.create!(terminal_code: "MSG-TERM", truck: truck, password: "123456")
  end
  let(:driver) { Driver.create!(driver_code: "MSG-DRIVER", name: "運転 花子") }
  let(:session_and_token) { DriverSession.issue!(vehicle_terminal: terminal, driver: driver) }
  let(:driver_session) { session_and_token.first }
  let(:token) { session_and_token.last }

  it "manages both template masters with separate CRUD screens" do
    post admin_message_templates_path,
         params: { admin_message_template: { content: "到着しました", active: true } }
    expect(response).to redirect_to(admin_message_templates_path)
    admin_template = AdminMessageTemplate.last

    get admin_message_templates_path
    expect(inertia_component).to eq("admin_message_templates/index")
    expect(inertia_props.fetch("message_templates").first).to include(
      "id" => admin_template.id, "content" => "到着しました"
    )
    patch admin_message_template_path(admin_template),
          params: { admin_message_template: { content: "到着予定です", active: false } }
    expect(admin_template.reload).to have_attributes(content: "到着予定です", active: false)

    post driver_message_templates_path,
         params: { driver_message_template: { content: "確認しました", active: true } }
    driver_template = DriverMessageTemplate.last
    get driver_message_templates_path
    expect(inertia_component).to eq("driver_message_templates/index")
    expect(inertia_props.fetch("message_templates").first)
      .to include("content" => "確認しました")
    delete driver_message_template_path(driver_template)
    expect(DriverMessageTemplate.exists?(driver_template.id)).to be(false)
  end

  it "sends admin templates and stores a visible message history" do
    template = AdminMessageTemplate.create!(content: "到着場所を連絡してください")

    expect {
      post truck_messages_path,
           params: { vehicle_terminal_id: terminal.id, template_id: template.id }
    }.to change(TruckMessage, :count).by(1)

    message = TruckMessage.last
    expect(message).to have_attributes(
      vehicle_terminal: terminal, sender_type: "admin", message_kind: "template",
      content: template.content
    )
    expect(ActionCable.server.pubsub.broadcasts(
      "truck_messages:vehicle_terminal:#{terminal.id}"
    )).to be_present

    get truck_messages_path, params: { vehicle_terminal_id: terminal.id }
    expect(inertia_component).to eq("truck_messages/index")
    expect(inertia_props.fetch("messages").first).to include(
      "content" => template.content, "sender_type" => "admin"
    )
    expect(AuditLog.where(subject_type: "TruckMessage", subject_id: message.id)).to be_present
  end

  it "allows driver template replies while moving and gates free text on server-side stopped state" do
    template = DriverMessageTemplate.create!(content: "了解しました")
    headers = { "Authorization" => [ "Bearer", token ].join(" ") }
    work_session = DriverWorkSession.create!(
      driver: driver, vehicle_terminal: terminal, started_at: Time.current
    )
    work_session.create_vehicle_inspection!(checked_at: Time.current)
    driver_session.update!(stopped: false)

    post api_v1_driver_messages_path, params: { template_id: template.id },
                                      headers: headers, as: :json
    expect(response).to have_http_status(:created)
    expect(response_json.dig("message", "content")).to eq(template.content)

    expect {
      post api_v1_driver_messages_path, params: { content: "自由入力" },
                                        headers: headers, as: :json
    }.not_to change(TruckMessage, :count)
    expect(response).to have_http_status(:unprocessable_entity)

    allow(TruckTracking::LocationBroadcaster).to receive(:call)
    patch "/api/v1/driver_session/status", params: { stopped: true },
                                           headers: headers, as: :json
    expect(response).to have_http_status(:success)
    expect(driver_session.reload).to be_stopped

    expect {
      post api_v1_driver_messages_path, params: { content: "停車して返信" },
                                        headers: headers, as: :json
    }.to change(TruckMessage, :count).by(1)
    expect(TruckMessage.last).to have_attributes(
      sender_type: "driver", message_kind: "free_text", content: "停車して返信"
    )
    expect(AuditLog.where(feature: "vehicle_terminals", action: "set_stopped")).to be_present

    get api_v1_driver_messages_path, headers: headers
    expect(response_json).to include("stopped" => true)
    expect(response_json.fetch("messages").map { |message| message["content"] })
      .to include("了解しました", "停車して返信")

    patch "/api/v1/driver_session/status", params: { stopped: false },
                                           headers: headers, as: :json
    expect(TruckTracking::LocationBroadcaster).to have_received(:call)
      .with(terminal.truck_id).twice
    expect {
      post api_v1_driver_messages_path, params: { content: "移動中" },
                                        headers: headers, as: :json
    }.not_to change(TruckMessage, :count)
  end

  it "rejects a message request without an active driver session" do
    post api_v1_driver_messages_path, params: { content: "未認証" }, as: :json

    expect(response).to have_http_status(:unauthorized)
    expect(TruckMessage.count).to eq(0)
  end

  private

  def response_json
    JSON.parse(response.body)
  end
end
