# frozen_string_literal: true

require 'bundler'
require 'bundler/setup'
require 'rspec/core/rake_task'
require 'rubocop/rake_task'

%w[flatware flatware-rspec flatware-cucumber].each do |gem_name|
  Bundler::GemHelper.install_tasks name: gem_name
end

RSpec::Core::RakeTask.new :spec do |task|
  task.pattern = FileList['spec/**/*_spec.rb']
  task.rspec_opts = %w[-f doc] if ENV['CI']
  task.verbose = false
end

RuboCop::RakeTask.new :lint

task default: %i[lint spec]
