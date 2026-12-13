# frozen_string_literal: true

class CustomersController < ApplicationController
  def index
    scope = Customer.search(**filter_params_for(Customer)).includes(:orders)
    customers, pagination = paginate(scope)

    rank_infos = Customers::CustomerRank.infos_for(customers)
    render inertia: "customers/index", props: {
      customers: customers.map { |customer|
        CustomerSerializer.new(customer, rank_info: rank_infos[customer.id]).base
      },
      pagination: pagination,
      filters: filter_params_for(Customer)
    }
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

  def create
    customer = Customer.new(customer_params)
    if customer.save
      redirect_to customers_path
    else
      redirect_with_errors(new_customer_path, customer)
    end
  end

  def edit
    customer = Customer.includes(:orders).find(params[:id])
    render inertia: "customers/edit", props: {
      customer: CustomerSerializer.new(customer).base
    }
  end

  def update
    customer = Customer.find(params[:id])
    if customer.update(customer_params.except(:code))
      redirect_to customers_path
    else
      redirect_with_errors(edit_customer_path(customer), customer)
    end
  end

  def destroy
    destroy_and_redirect(Customer.find(params[:id]), customers_path)
  end

  private

  # ポイント残高は注文処理と手動増減でのみ増減するため、フォームからは受け取らない
  def customer_params
    params.require(:customer).permit(:code, :name, :address, :phone, :email)
  end
end
