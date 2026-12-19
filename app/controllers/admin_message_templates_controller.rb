# frozen_string_literal: true

class AdminMessageTemplatesController < ApplicationController
  include MasterCrud

  FORM_FIELDS = %i[content active].freeze

  master_crud AdminMessageTemplate, permitted: FORM_FIELDS

  def index
    render_paginated_master_index("admin_message_templates/index", :message_templates,
                                  AdminMessageTemplate.order(:id)) do |templates|
      templates.map { |template| serialize(template) }
    end
  end

  def new
    render inertia: "admin_message_templates/new",
           props: { message_template: { content: "", active: true } }
  end

  def edit
    render inertia: "admin_message_templates/edit",
           props: { message_template: serialize(AdminMessageTemplate.find(params[:id])) }
  end

  private

  def serialize(template)
    { id: template.id, content: template.content, active: template.active }
  end
end
