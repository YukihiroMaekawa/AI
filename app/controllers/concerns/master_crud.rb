# frozen_string_literal: true

# マスターCRUDの共通処理（画面用）。
# 登録・更新・削除の流れ（保存できたら一覧へ、失敗したらエラー付きで
# フォームへ戻す）はマスター間で同じためここに一本化し、各コントローラは
# 対象モデル・許可する属性・更新時に受け付けない属性（コード等の不変項目）
# だけを宣言する。一覧・新規・編集の props 組み立てはマスターごとに違うため
# 各コントローラに残す。検証と削除可否はモデル側が持つ。
module MasterCrud
  extend ActiveSupport::Concern

  class_methods do
    attr_reader :master_model, :master_permitted_attributes, :master_immutable_attributes

    def master_crud(model, permitted:, immutable: [])
      @master_model = model
      @master_permitted_attributes = permitted
      @master_immutable_attributes = immutable
    end
  end

  def create
    record = master_model.new(master_params)
    if record.save
      redirect_to master_index_path
    else
      redirect_with_errors(master_new_path, record)
    end
  end

  def update
    record = master_model.find(params[:id])
    if record.update(master_params.except(*self.class.master_immutable_attributes))
      redirect_to master_index_path
    else
      redirect_with_errors(master_edit_path(record), record)
    end
  end

  def destroy
    destroy_and_redirect(master_model.find(params[:id]), master_index_path)
  end

  private

  # 絞り込み＋ページング付き一覧の共通描画。
  # ブロックにはページング済みレコードを渡し、props の配列を返してもらう
  # （シリアライズ方法はマスターごとに違うため）。
  # extra_props は画面文言に使うサーバー定数など、一覧以外の props を足す口
  def render_paginated_master_index(component, key, scope, extra_props: {})
    records, pagination = paginate(scope)
    render inertia: component, props: {
      key => yield(records),
      pagination: pagination,
      filters: filter_params_for(master_model)
    }.merge(extra_props)
  end

  def master_model
    self.class.master_model
  end

  def master_params
    params.require(master_model.model_name.param_key)
          .permit(*self.class.master_permitted_attributes)
  end

  def master_index_path
    public_send("#{master_model.model_name.route_key}_path")
  end

  def master_new_path
    public_send("new_#{master_model.model_name.singular_route_key}_path")
  end

  def master_edit_path(record)
    public_send("edit_#{master_model.model_name.singular_route_key}_path", record)
  end
end
