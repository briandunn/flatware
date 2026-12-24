Feature: SimpleCov

  Scenario: the report waits for workers that are slow to store their coverage
    Given a file named "lib/greeter.rb" with:
      """
      class Greeter
        def greet
          'hello'
        end
      end
      """
    And a file named "spec/spec_helper.rb" with:
      """
      require 'simplecov'
      SimpleCov.start { merge_subprocesses true }
      require_relative '../lib/greeter'
      """
    And a file named "spec/flatware_helper.rb" with:
      """
      require 'flatware/simplecov'

      Flatware.configure do |conf|
        conf.before_fork { require_relative 'spec_helper' }
        conf.after_fork { at_exit { sleep 0.5 } }
      end
      """
    And the following spec:
      """
      describe Greeter do
        it { expect(subject.greet).to eq 'hello' }
      end
      """
    When I run flatware with "rspec -r ./spec/flatware_helper"
    Then the output contains the following line:
      """
      Line coverage: 3 / 3 (100.00%)
      """
