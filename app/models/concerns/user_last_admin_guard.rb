# frozen_string_literal: true

# 最後の有効な管理者の締め出し防止（User の責務のうち管理者ガード）。
# 最後の「ログインできる管理者」は削除・無効化・未認証化・
# 管理者ロール以外への変更ができない。判定を直列化するため、
# 管理者を減らす更新・削除同士は advisory lock で競合を防ぐ。
module UserLastAdminGuard
  extend ActiveSupport::Concern

  included do
    # 最後の管理者ガードの判定を直列化する（下の keep_at_least_one_admin 参照）
    before_validation :lock_last_admin_guard, on: :update
    validate :keep_at_least_one_admin, on: :update

    before_destroy :ensure_not_last_admin, prepend: true
  end

  private

  # ログインできる（有効かつ認証済み）管理者かどうか
  def loginable_admin?
    admin? && active? && confirmed?
  end

  def other_loginable_admin_exists?
    User.active.confirmed.joins(:role).where(roles: { admin: true }).where.not(id: id).exists?
  end

  # 変更前が「ログインできる管理者」かどうか（DB の変更前値で見る）
  def was_loginable_admin?
    active_was && confirmed_at_was.present? &&
      Role.find_by(id: role_id_was)&.admin?
  end

  # DB 上の現在値で「ログインできる管理者」かどうか。
  # 読み込み後に管理者へ昇格していた場合も拾うため、古いインスタンスの
  # 変更前値だけでなく DB の現在値でも判定する
  def loginable_admin_in_db?
    User.active.confirmed.joins(:role)
        .where(id: id, roles: { admin: true }).exists?
  end

  # この更新で「ログインできる管理者」でなくなるかどうか
  def losing_loginable_admin?
    (was_loginable_admin? || loginable_admin_in_db?) &&
      !(active? && confirmed? && role&.admin?)
  end

  def acquire_last_admin_guard_lock
    self.class.connection.execute(
      "SELECT pg_advisory_xact_lock(hashtext('users:last_admin_guard'))"
    )
  end

  # 管理者を減らす更新・削除同士を advisory lock で直列化する。
  # ロック無しだと、管理者2人が同時に互いを無効化・降格・削除したときに
  # 両方とも「他に管理者がいる」と判定して管理者0人になり得る。
  # ロックはトランザクション終了まで保持され、後続は先行のコミット後に
  # 判定し直す。管理者を減らさない更新では取らない
  # （認証完了のように行ロック保持中の更新と競合させないため）
  def lock_last_admin_guard
    acquire_last_admin_guard_lock if losing_loginable_admin?
  end

  def keep_at_least_one_admin
    # 変更前が「ログインできる管理者」で、他にログインできる管理者が
    # いない場合に、無効化・未認証化・管理者ロール以外への変更を止める
    return unless losing_loginable_admin?
    return if other_loginable_admin_exists?

    errors.add(:base, "最後の管理者は無効化・ロール変更できません")
  end

  def ensure_not_last_admin
    return unless loginable_admin? || loginable_admin_in_db?

    # 更新側と同じ advisory lock で直列化してから DB の現在値で判定し直す
    acquire_last_admin_guard_lock
    return unless loginable_admin_in_db?
    return if other_loginable_admin_exists?

    errors.add(:base, "最後の管理者は削除できません")
    throw(:abort)
  end
end
