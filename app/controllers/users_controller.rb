# frozen_string_literal: true

# ユーザー管理（登録・編集・削除・ロール割当）。
# パスワードは登録時に必須、編集時は入力があったときだけ変更する。
class UsersController < ApplicationController
  def index
    scope = User.search(**filter_params_for(User))
    records, pagination = paginate(scope)
    render inertia: "users/index", props: {
      users: records.map { |user| serialize(user) },
      pagination: pagination,
      filters: filter_params_for(User)
    }
  end

  def new
    render inertia: "users/new", props: {
      user: { login_id: "", name: "", role_id: Role.admin_role.id, active: true },
      roles: role_options
    }
  end

  def create
    user = User.new(user_params)
    if user.save
      redirect_to users_path
    else
      redirect_with_errors(new_user_path, user)
    end
  end

  def edit
    user = User.find(params[:id])
    render inertia: "users/edit", props: { user: serialize(user), roles: role_options }
  end

  def update
    user = User.find(params[:id])
    if user.update(user_params)
      redirect_to users_path
    else
      redirect_with_errors(edit_user_path(user), user)
    end
  end

  def destroy
    user = User.find(params[:id])
    if user == current_user
      redirect_to users_path, inertia: { errors: { base: "自分自身は削除できません" } }
    else
      destroy_and_redirect(user, users_path)
    end
  end

  private

  def user_params
    # フォームは平坦に送る。password はカラムでないため wrap_parameters で
    # 作られるネストには含まれないので、トップレベルとネストの両方から拾う
    keys = %i[login_id name role_id active password password_confirmation]
    permitted = params.permit(*keys)
    permitted.merge!(params[:user].permit(*keys)) if params[:user].is_a?(ActionController::Parameters)
    # 編集時にパスワード未入力なら変更しない
    if permitted[:password].blank?
      permitted.delete(:password)
      permitted.delete(:password_confirmation)
    end
    permitted
  end

  def role_options
    Role.ordered.map { |role| { id: role.id, label: role.name } }
  end

  def serialize(user)
    {
      id: user.id,
      login_id: user.login_id,
      name: user.name,
      role_id: user.role_id,
      role_name: user.role.name,
      active: user.active,
      active_label: user.active? ? "有効" : "無効",
      is_current_user: user == current_user
    }
  end
end
