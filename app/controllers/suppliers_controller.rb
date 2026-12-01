# frozen_string_literal: true

class SuppliersController < ApplicationController
  def index
    scope = Supplier.search(code: params[:code], name: params[:name])
    suppliers, pagination = paginate(scope)

    render inertia: "suppliers/index", props: {
      suppliers: suppliers.map { |supplier| serialize(supplier) },
      pagination: pagination,
      filters: { code: params[:code] || "", name: params[:name] || "" }
    }
  end

  def new
    render inertia: "suppliers/new", props: {
      supplier: { code: "", name: "", address: "" }
    }
  end

  def create
    supplier = Supplier.new(supplier_params)
    if supplier.save
      redirect_to suppliers_path
    else
      redirect_with_errors(new_supplier_path, supplier)
    end
  end

  def edit
    supplier = Supplier.find(params[:id])
    render inertia: "suppliers/edit", props: { supplier: serialize(supplier) }
  end

  def update
    supplier = Supplier.find(params[:id])
    if supplier.update(supplier_params.except(:code))
      redirect_to suppliers_path
    else
      redirect_with_errors(edit_supplier_path(supplier), supplier)
    end
  end

  def destroy
    destroy_and_redirect(Supplier.find(params[:id]), suppliers_path)
  end

  private

  def supplier_params
    params.require(:supplier).permit(:code, :name, :address)
  end

  def serialize(supplier)
    {
      id: supplier.id,
      code: supplier.code,
      name: supplier.name,
      address: supplier.address || ""
    }
  end
end
