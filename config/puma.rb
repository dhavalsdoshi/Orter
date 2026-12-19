rails_env = ENV.fetch('RAILS_ENV', 'development')
environment rails_env

if rails_env == 'production'
  # Change to match your CPU core count
  workers 4

  # Min and Max threads per worker
  threads 4, 24

  shared_dir = "/root/apps/orter/tmp"

  # Rails reconnects to the database by itself in each forked worker.
  preload_app!

  # Set up socket location
  bind "unix://#{shared_dir}/sockets/puma.sock?backlog=4096"

  # Logging
  stdout_redirect "#{shared_dir}/log/puma.stdout.log", "#{shared_dir}/log/puma.stderr.log", true

  # Set master PID and state locations
  pidfile "#{shared_dir}/pids/puma.pid"
  state_path "#{shared_dir}/pids/puma.state"
  activate_control_app
else
  threads 1, 5
  port ENV.fetch('PORT', 3000)
end
