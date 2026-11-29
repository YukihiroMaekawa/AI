# frozen_string_literal: true

class HomeController < InertiaController
  def index
    render inertia: {
      message: "Hello World",
      description: "倉庫管理システムの土台が動作しています（Rails + Inertia + React + PostgreSQL）"
    }
  end
end
