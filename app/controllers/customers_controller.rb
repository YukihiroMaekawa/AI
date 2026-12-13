# frozen_string_literal: true

class CustomersController < ApplicationController
  include MasterCrud

  # ポイント残高は注文処理と手動増減でのみ増減するため、フォームからは受け取らない
  master_crud Customer, permitted: %i[code name address phone email], immutable: %i[code]

  def index
    scope = Customer.search(**filter_params_for(Customer)).includes(:orders)
    render_paginated_master_index("customers/index", :customers, scope) do |customers|
      rank_infos = Customers::CustomerRank.infos_for(customers)
      customers.map { |customer|
        CustomerSerializer.new(customer, rank_info: rank_infos[customer.id]).base
      }
    end
  end

  def show
    customer = Customer.includes(:orders).find(params[:id])
    transactions, pagination = paginate(customer.point_transactions)

    render inertia: "customers/show", props: {
      customer: CustomerSerializer.new(customer).detail(
        point_transactions: transactions,
        orders: customer.recent_orders,
        inquiries: customer.recent_inquiries
      ),
      pagination: pagination
    }
  end

  def new
    render inertia: "customers/new", props: {
      customer: { code: "", name: "", address: "", phone: "", email: "" }
    }
  end

  def edit
    customer = Customer.includes(:orders).find(params[:id])
    render inertia: "customers/edit", props: {
      customer: CustomerSerializer.new(customer).base
    }
  end
end
