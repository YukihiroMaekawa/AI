class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # 一覧のページネーション共通処理（Pagination concern）
  include Pagination

  # 一覧の絞り込みパラメータ取り出し共通処理（ListFilters concern）
  include ListFilters

  # 全リクエストの監査ログ記録（AuditLogging concern）
  include AuditLogging

  # ログイン認証と画面ごとのアクセス判定（Authentication concern）
  include Authentication

  # サイドバー表示とヘッダーのユーザー表示、操作ボタンの表示可否に使う
  # 共通 props。メニューは参照できる画面だけを ScreenCatalog から
  # 組み立て、permissions は画面ごとの操作可否（サーバー判定の結果）を
  # 渡す。フロントはアイコン対応と描画だけに使う。
  inertia_share auth: -> {
    if current_user
      {
        user: {
          name: current_user.name,
          email: current_user.email,
          role_name: current_user.role.name
        },
        menu: ScreenCatalog.menu_for(current_user.screen_keys),
        permissions: current_user.permissions
      }
    end
  }

  private

  # バリデーションエラー付きでフォーム画面へ戻す共通処理
  def redirect_with_errors(path, record)
    redirect_to path, inertia: { errors: record.errors.to_hash(true) }
  end

  # 削除して一覧へ戻す共通処理（マスター系の destroy 用）。
  # モデル側の削除ガードで失敗した場合は、理由（:base の最初のエラー）を
  # 一覧側に表示する。
  def destroy_and_redirect(record, path)
    unless record.destroy
      return redirect_to path, inertia: { errors: { base: record.errors[:base].first } }
    end

    redirect_to path
  end
end
