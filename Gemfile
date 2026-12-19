source 'https://rubygems.org'

ruby file: '.ruby-version'

gem 'rails', '~> 8.1.4'
gem 'puma'
gem 'mysql2'

gem 'prawn'
gem 'prawn-table'

gem 'recaptcha', :require => 'recaptcha/rails'
gem 'figaro'

gem 'omniauth-google-oauth2'
gem 'omniauth-rails_csrf_protection'

gem 'sprockets-rails'
gem 'terser'
gem 'haml'
gem 'jquery-rails'

gem 'rack-timeout'

group :production do
  gem 'newrelic_rpm'
end

group :development, :test do
  gem 'debug', :platforms => [:mri, :windows], :require => 'debug/prelude'
end

group :development do
  # Access an IRB console on exception pages or by using <%= console %> anywhere in the code.
  gem 'web-console'
  gem 'listen'
end

gem 'tzinfo-data', :platforms => [:windows, :jruby]
