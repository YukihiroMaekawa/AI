# frozen_string_literal: true

class DriverMessageTemplatesController < ApplicationController
  include MasterCrud

  FORM_FIELDS = %i[content active].freeze

  master_crud DriverMessageTemplate, permitted: FORM_FIELDS

  def index
    render_paginated_master_index("driver_message_templates/index", :message_templates,
                                  DriverMessageTemplate.order(:id)) do |templates|
      templates.map { |template| serialize(template) }
    end
  end

  def new
    render inertia: "driver_message_templates/new",
           props: { message_template: { content: "", active: true } }
  end

  def edit
    render inertia: "driver_message_templates/edit",
           props: { message_template: serialize(DriverMessageTemplate.find(params[:id])) }
  end

  private

  def serialize(template)
    { id: template.id, content: template.content, active: template.active }
  end
end
