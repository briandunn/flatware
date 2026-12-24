# frozen_string_literal: true

require 'simplecov'

module Flatware
  # Makes the parent process write SimpleCov's report after every worker exits.
  # Requires SimpleCov 1.0 or later.
  #
  # Load this file in the parent process before it forks, such as from
  # `spec/flatware_helper.rb`. PARENT_PID is wrong if a worker loads it first.
  class SimpleCovAdapter < ::SimpleCov::ParallelAdapters::Base
    PARENT_PID = Process.pid

    class << self
      def active?
        true
      end

      def first_worker?
        Process.pid == PARENT_PID
      end

      def wait_for_siblings
        Process.waitall
      end
    end
  end
end

SimpleCov::ParallelAdapters.register Flatware::SimpleCovAdapter
