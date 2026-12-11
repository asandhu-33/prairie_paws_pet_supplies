# Handles checkout flow, tax calculation, order creation, and Stripe payments
class CheckoutsController < ApplicationController
  before_action :authenticate_user!
  before_action :ensure_cart_not_empty, only: %i[show create]

  # Display checkout form and calculated invoice
  def show
    @provinces = Province.order(:name)
    load_cart_items
    @selected_province = resolve_selected_province
    @invoice = Order.calculate_invoice(@subtotal, @selected_province)

    # Pre-fill customer shipping details from current user profile
    @customer_details = {
      name: current_user.name,
      address: current_user.address,
      city: current_user.city,
      postal_code: current_user.postal_code,
      province_id: @selected_province&.id
    }
  end

  # Create order, adjust stock, and redirect to Stripe Checkout
  def create
    @provinces = Province.order(:name)
    load_cart_items

    checkout_params = params.fetch(:checkout, {}).permit(:name, :address, :city, :postal_code, :province_id)
    province = Province.find_by(id: checkout_params[:province_id].presence || current_user.province_id)

    # Require a valid province before computing taxes or creating an order
    unless province
      @selected_province = nil
      @invoice = Order.calculate_invoice(@subtotal, nil)
      @customer_details = checkout_params.to_h.symbolize_keys
      flash.now[:alert] = "Please select your province to calculate taxes and complete checkout."
      render :show, status: :unprocessable_entity
      return
    end

    @selected_province = province
    @invoice = Order.calculate_invoice(@subtotal, province)
    @customer_details = {
      name: checkout_params[:name].presence || current_user.name,
      address: checkout_params[:address].presence || current_user.address,
      city: checkout_params[:city].presence || current_user.city,
      postal_code: checkout_params[:postal_code].presence || current_user.postal_code,
      province_id: province.id
    }

    order = nil

    # Save user profile, order, line items, and stock updates together
    ActiveRecord::Base.transaction do
      current_user.update!(
        name: @customer_details[:name],
        address: @customer_details[:address],
        city: @customer_details[:city],
        postal_code: @customer_details[:postal_code],
        province: province
      )

      order = current_user.orders.create!(
        province: province,
        order_number: generate_order_number,
        status: "new",
        shipping_address: @customer_details[:address],
        shipping_city: @customer_details[:city],
        shipping_postal_code: @customer_details[:postal_code],
        shipping_province: province.name,
        subtotal: @invoice[:subtotal],
        gst_rate: @invoice[:gst_rate],
        pst_rate: @invoice[:pst_rate],
        hst_rate: @invoice[:hst_rate],
        gst_amount: @invoice[:gst_amount],
        pst_amount: @invoice[:pst_amount],
        hst_amount: @invoice[:hst_amount],
        tax_total: @invoice[:tax_total],
        total: @invoice[:total]
      )

      @cart_items.each do |item|
        product = item[:product]
        qty = item[:quantity]

        order.order_items.create!(
          product: product,
          quantity: qty,
          unit_price: product.price
        )

        # Decrement inventory without dropping below zero
        if product.stock.present?
          updated_stock = [ product.stock - qty, 0 ].max
          product.update!(stock: updated_stock)
        end
      end
    end

    # Convert order total to cents for Stripe
    amount_in_cents = (order.total.to_d * 100).round

    # Create Stripe Checkout session
    session = Stripe::Checkout::Session.create(
      mode: "payment",
      customer_email: current_user.email,
      line_items: [
        {
          price_data: {
            currency: "cad",
            product_data: {
              name: "Prairie Paws Order ##{order.order_number}"
            },
            unit_amount: amount_in_cents
          },
          quantity: 1
        }
      ],
      metadata: {
        order_id: order.id
      },
      success_url: "#{success_checkout_url}?session_id={CHECKOUT_SESSION_ID}",
      cancel_url: "#{cancel_checkout_url}?order_id=#{order.id}"
    )

    redirect_to session.url, allow_other_host: true
  rescue ActiveRecord::RecordInvalid => e
    @invoice = Order.calculate_invoice(@subtotal, @selected_province)
    flash.now[:alert] = "Could not complete checkout: #{e.record.errors.full_messages.to_sentence}"
    render :show, status: :unprocessable_entity
  rescue Stripe::StripeError => e
    @invoice = Order.calculate_invoice(@subtotal, @selected_province)
    flash.now[:alert] = "Payment service error: #{e.message}"
    render :show, status: :unprocessable_entity
  end

  # Verify Stripe payment and mark order as paid
  def success
    session_id = params[:session_id].presence
    if session_id.blank?
      redirect_to cart_path, alert: "Missing payment session information."
      return
    end

    checkout_session = Stripe::Checkout::Session.retrieve(session_id)
    order = current_user.orders.find_by(id: checkout_session.metadata&.[]("order_id"))

    if order.nil?
      redirect_to orders_path, alert: "Order could not be matched to this payment."
      return
    end

    # Mark paid, clear session cart, and redirect to order summary
    if checkout_session.payment_status == "paid"
      payment_ref = checkout_session.payment_intent.presence || checkout_session.id
      order.update!(status: "paid", stripe_payment_id: payment_ref)
      session[:cart] = {}
      redirect_to order_path(order), notice: "Payment confirmed! Order ##{order.order_number} is now paid."
    else
      redirect_to checkout_path, alert: "Payment was not completed yet."
    end
  rescue Stripe::StripeError => e
    redirect_to checkout_path, alert: "Could not verify payment with Stripe: #{e.message}"
  end

  # Handle cancelled Stripe Checkout session
  def cancel
    redirect_to checkout_path, alert: "Payment was cancelled. Your order remains unpaid with status 'new'."
  end

  private

  # Redirect back to cart if there are no items to check out
  def ensure_cart_not_empty
    return if current_cart.values.sum(&:to_i) > 0

    redirect_to cart_path, alert: "Your cart is empty. Add products before checking out."
  end

  # Build cart item list and calculate subtotal from session cart
  def load_cart_items
    @cart_items = []
    @subtotal = BigDecimal("0")

    current_cart.each do |product_id_str, raw_qty|
      product = Product.find_by(id: product_id_str.to_i)
      quantity = raw_qty.to_i
      next if product.nil? || quantity <= 0

      line_total = product.price.to_d * quantity
      @subtotal += line_total
      @cart_items << {
        product: product,
        quantity: quantity,
        line_total: line_total
      }
    end
  end

  # Pick province from params first, falling back to the user's saved province
  def resolve_selected_province
    province_id = params[:province_id].presence || params.dig(:checkout, :province_id).presence
    if province_id
      Province.find_by(id: province_id)
    else
      current_user.province
    end
  end

  # Generate a unique order number (e.g. PP-20261211-A1B2C3)
  def generate_order_number
    "PP-#{Time.current.strftime('%Y%m%d')}-#{SecureRandom.hex(3).upcase}"
  end
end
