# frozen_string_literal: true

class CustomersController < ApplicationController
  include MasterCrud

  # ポイント残高は注文処理と手動増減でのみ増減するため、フォームからは受け取らない
  master_crud Customer, permitted: %i[code name address phone email], immutable: %i[code]

  def index
    scope = Customer.search(**filter_params_for(Customer))
    render_paginated_master_index("customers/index", :customers, scope) do |customers|
      rank_infos = Customers::CustomerRank.infos_for(customers)
      # 注文件数は集計クエリでまとめて求める（全注文をメモリに読み込まない）
      orders_counts = Order.where(customer_id: customers.map(&:id)).group(:customer_id).count
      customers.map { |customer|
        CustomerSerializer.new(customer, rank_info: rank_infos[customer.id],
                                         orders_count: orders_counts.fetch(customer.id, 0)).base
      }
    end
  end

  def show
    customer = Customer.find(params[:id])
    transactions, pagination = paginate(customer.point_transactions)
    pending_requests = customer.point_adjustment_requests.pending.includes(:requester, :approver)
                               .order(created_at: :desc, id: :desc)

    render inertia: "customers/show", props: {
      customer: CustomerSerializer.new(customer).detail(
        point_transactions: transactions,
        orders: customer.recent_orders,
        inquiries: customer.recent_inquiries
      ),
      pending_point_adjustment_requests: pending_requests.map { |request|
        {
          id: request.id,
          direction_label: request.direction_label,
          points: request.points,
          requester_name: request.requester.name,
          approver_name: request.approver.name,
          created_at: request.created_at.iso8601
        }
      },
      pagination: pagination
    }
  end

  def new
    render inertia: "customers/new", props: {
      customer: { code: "", name: "", address: "", phone: "", email: "" }
    }
  end

  def edit
    customer = Customer.find(params[:id])
    render inertia: "customers/edit", props: {
      customer: CustomerSerializer.new(customer).base
    }
  end
end
