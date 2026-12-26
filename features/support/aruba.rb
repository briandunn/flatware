Aruba.configure do |config|
  config.startup_wait_time = 0.1
  config.io_wait_timeout = config.exit_timeout = 3
end
