# frozen_string_literal: true

# ロール権限管理。admin（管理者）は全画面・全操作チェック済みで表示し編集不可。
# カスタムロールは画面ごとに操作別権限（参照・追加・編集・削除）を設定する。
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
      role: { name: "", permissions: {} },
      screen_groups: ScreenCatalog.grouped,
      operations: ScreenCatalog.operations
    }
  end

  def create
    role = Role.new(name: role_params[:name])
    if save_with_permissions(role)
      redirect_to roles_path
    else
      redirect_with_errors(new_role_path, role)
    end
  end

  def edit
    role = Role.find(params[:id])
    render inertia: "roles/edit", props: {
      role: serialize(role).merge(permissions: granted_permissions(role)),
      screen_groups: ScreenCatalog.grouped,
      operations: ScreenCatalog.operations
    }
  end

  def update
    role = Role.find(params[:id])
    return redirect_admin_not_editable unless role.editable?

    role.name = role_params[:name]
    if save_with_permissions(role)
      redirect_to roles_path
    else
      redirect_with_errors(edit_role_path(role), role)
    end
  end

  def destroy
    destroy_and_redirect(Role.find(params[:id]), roles_path)
  end

  private

  # ロール本体と権限を1トランザクションで保存する
  # （権限の保存に失敗したらロール名の変更も残さない）
  def save_with_permissions(role)
    Role.transaction do
      return false unless role.save

      role.replace_permissions!(role_params[:permissions])
    end
    true
  end

  # 画面キー → 有効な操作キー配列（権限設定フォームの初期値。
  # admin は全画面・全操作チェック済みで表示する）
  def granted_permissions(role)
    role.permissions.transform_values do |operations|
      operations.select { |_key, granted| granted }.keys
    end
  end

  def redirect_admin_not_editable
    redirect_to roles_path, inertia: { errors: { base: "管理者ロールは編集できません" } }
  end

  def role_params
    # permissions はカラムでないため wrap_parameters で作られるネストには
    # 含まれないので、トップレベルとネストの両方から拾う
    permitted = params.permit(:name, permissions: permission_param_keys)
    if params[:role].is_a?(ActionController::Parameters)
      permitted.merge!(params[:role].permit(:name, permissions: permission_param_keys))
    end
    permitted
  end

  # permissions: { 画面キー => [操作キー, ...] } の許可形（カタログが正）
  def permission_param_keys
    ScreenCatalog.keys.to_h { |key| [ key, [] ] }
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
