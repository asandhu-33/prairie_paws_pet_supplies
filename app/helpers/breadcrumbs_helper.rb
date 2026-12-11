module BreadcrumbsHelper
  MAX_BREADCRUMB_DEPTH = 3

  def location_breadcrumbs
    return [] if current_page?(root_path)

    crumbs = [ { label: "Home", path: root_path } ]

    if controller_name == "products"
      case action_name
      when "index"
        crumbs << { label: "Products", path: products_path }
        if @selected_category.present?
          crumbs << { label: @selected_category.name, path: nil }
        end
      when "show"
        if defined?(@product) && @product.present?
          if @product.category.present?
            crumbs << {
              label: @product.category.name,
              path: products_path(category_id: @product.category.id)
            }
          else
            crumbs << { label: "Products", path: products_path }
          end
          crumbs << { label: @product.name, path: nil }
        else
          crumbs << { label: "Products", path: products_path }
        end
      end
    elsif controller_name == "pages" && action_name == "show"
      page_title = params[:slug].to_s.titleize.presence || "Page"
      crumbs << { label: page_title, path: nil }
    elsif controller_name == "carts" && action_name == "show"
      crumbs << { label: "Shopping Cart", path: nil }
    elsif controller_name == "checkouts"
      crumbs << { label: "Cart", path: cart_path }
      crumbs << { label: "Checkout", path: action_name == "show" ? nil : checkout_path }
    elsif controller_name == "orders"
      crumbs << { label: "Orders", path: action_name == "index" ? nil : orders_path }
      if action_name == "show" && defined?(@order) && @order.present?
        crumbs << { label: "Order ##{@order.id}", path: nil }
      end
    end

    crumbs.first(MAX_BREADCRUMB_DEPTH)
  end
end
