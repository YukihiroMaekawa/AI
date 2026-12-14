# frozen_string_literal: true

# ロール権限管理。admin（管理者）は全画面チェック済みで表示し編集不可。
# カスタムロールは画面ごとにアクセス可否を設定する。
class RolesController < ApplicationController
  def index
    scope = Role.search(**filter_params_for(Role))
    records, pagination = paginate(scope)
    render inertia: "roles/index", props: {
      roles: records.map { |role| serialize(role) },
      pagination: pagination,
      filters: filter_params_for(Role)
    }
  end

  def new
    render inertia: "roles/new", props: {
      role: { name: "", screen_keys: [] },
      screen_groups: ScreenCatalog.grouped
    }
  end

  def create
    role = Role.new(name: role_params[:name])
    if role.save
      role.replace_screen_keys!(role_params[:screen_keys])
      redirect_to roles_path
    else
      redirect_with_errors(new_role_path, role)
    end
  end

  def edit
    role = Role.find(params[:id])
    render inertia: "roles/edit", props: {
      role: serialize(role).merge(screen_keys: role.screen_keys),
      screen_groups: ScreenCatalog.grouped
    }
  end

  def update
    role = Role.find(params[:id])
    return redirect_admin_not_editable unless role.editable?

    if role.update(name: role_params[:name])
      role.replace_screen_keys!(role_params[:screen_keys])
      redirect_to roles_path
    else
      redirect_with_errors(edit_role_path(role), role)
    end
  end

  def destroy
    destroy_and_redirect(Role.find(params[:id]), roles_path)
  end

  private

  def redirect_admin_not_editable
    redirect_to roles_path, inertia: { errors: { base: "管理者ロールは編集できません" } }
  end

  def role_params
    # screen_keys はカラムでないため wrap_parameters で作られるネストには
    # 含まれないので、トップレベルとネストの両方から拾う
    permitted = params.permit(:name, screen_keys: [])
    if params[:role].is_a?(ActionController::Parameters)
      permitted.merge!(params[:role].permit(:name, screen_keys: []))
    end
    permitted
  end

  def serialize(role)
    {
      id: role.id,
      name: role.name,
      admin: role.admin?,
      editable: role.editable?,
      users_count: role.users.count,
      screens_count: role.screen_keys.size,
      screens_total: ScreenCatalog.keys.size
    }
  end
end
