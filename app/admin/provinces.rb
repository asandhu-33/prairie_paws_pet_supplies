ActiveAdmin.register Province do
  permit_params :name, :code, :gst_rate, :pst_rate, :hst_rate

  index do
    selectable_column
    id_column
    column :name
    column :code
    column("GST Rate") { |p| number_to_percentage(Order.normalize_rate(p.gst_rate) * 100, precision: 3, strip_insignificant_zeros: true) }
    column("PST Rate") { |p| number_to_percentage(Order.normalize_rate(p.pst_rate) * 100, precision: 3, strip_insignificant_zeros: true) }
    column("HST Rate") { |p| number_to_percentage(Order.normalize_rate(p.hst_rate) * 100, precision: 3, strip_insignificant_zeros: true) }
    actions
  end

  filter :name
  filter :code
  filter :gst_rate
  filter :pst_rate
  filter :hst_rate

  form do |f|
    f.semantic_errors
    f.inputs "Province / Territory Tax Rates (Enter as decimals, e.g. 0.05 for 5%)" do
      f.input :name
      f.input :code
      f.input :gst_rate, step: "0.00001"
      f.input :pst_rate, step: "0.00001"
      f.input :hst_rate, step: "0.00001"
    end
    f.actions
  end
end
