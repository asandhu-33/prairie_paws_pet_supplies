env_file = Rails.root.join(".env")
if File.exist?(env_file)
  File.readlines(env_file, chomp: true).each do |line|
    next if line.blank? || line.start_with?("#") || !line.include?("=")

    key, value = line.split("=", 2)
    clean_value = value.strip.gsub(/\A['"]|['"]\z/, "")
    ENV[key.strip] = clean_value if clean_value.present?
  end
end

Stripe.api_key = ENV["STRIPE_SECRET_KEY"]
