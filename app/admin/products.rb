ActiveAdmin.register Product do
  permit_params :name, :description, :price, :stock, :on_sale, :category_id, :image

  index do
    selectable_column
    id_column
    column("Image") do |product|
      if product.image.attached?
        image_tag url_for(product.image), style: "max-height: 50px; max-width: 50px; object-fit: cover;"
      else
        status_tag "No Image"
      end
    end
    column :name
    column :category
    column :price
    column :stock
    column :on_sale
    actions
  end

  show do
    attributes_table do
      row :id
      row :name
      row :category
      row :description
      row :price
      row :stock
      row :on_sale
      row :image do |product|
        if product.image.attached?
          image_tag url_for(product.image), style: "max-height: 200px;"
        else
          "No image attached"
        end
      end
      row :created_at
      row :updated_at
    end
  end

  filter :name
  filter :category
  filter :price
  filter :on_sale

  form do |f|
    f.semantic_errors
    f.inputs "Product Details" do
      f.input :category
      f.input :name
      f.input :description
      f.input :price
      f.input :stock
      f.input :on_sale
      f.input :image, as: :file, hint: (
        if f.object.image.attached? && f.object.image.persisted?
          image_tag(url_for(f.object.image), style: "max-height: 120px; margin-top: 8px;")
        else
          content_tag(:span, "Upload a JPG, PNG, or WebP image for this product.")
        end
      )
    end
    f.actions
  end
end
