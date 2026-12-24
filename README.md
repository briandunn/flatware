# Flatware

Flatware parallelizes your test suite to significantly reduce test time.

### Flatware

Add the runners you need to your Gemfile:

```ruby
gem 'flatware-rspec', require: false    # one
gem 'flatware-cucumber', require: false # or both
```

then run

```sh
bundle install
```

## Usage

### Cucumber

To run your entire suite with the default cucumber options, add the `flatware-cucumber` gem and just:

```sh
$ flatware cucumber
```

### RSpec

To run your entire suite with the default rspec options add the `flatware-rspec` gem and just:

```sh
$ flatware rspec
```

The rspec runner can balance worker loads, making your suite even faster.

It forms balanced groups of spec files according to their last run times, if
you've set `example_status_persistence_file_path` in your [RSpec config].

[RSpec config]: https://rspec.info/features/3-13/rspec-core/command-line/only-failures/

For this to work the configuration option must be loaded before any specs are run. The `.rspec` file is one way to achieve this:

    --require spec_helper

But beware, if you're using ActiveRecord in your suite you'll need to avoid doing things that cause it to establish a database connection in `spec_helper.rb`. If ActiveRecord connects before flatware forks off workers, each will die messily. All of this will just work if you're following [the recommended pattern of splitting your helpers into `spec_helper` and `rails_helper`](https://github.com/rspec/rspec-rails/blob/v3.8.2/lib/generators/rspec/install/templates/spec/rails_helper.rb). Another option is to use [the configurable hooks](
#faster-startup-with-activerecord
).

### Options

If you'd like to limit the number of forked workers, you can pass the 'w' flag:

```sh
$ flatware rspec -w 3
```

You can also pass most cucumber/rspec options to Flatware. For example, to run only
features that are not tagged 'javascript', you can:

```sh
$ flatware cucumber -t 'not @javascript'
```

Additionally, for either cucumber or rspec you can specify a directory:

```sh
$ flatware rspec spec/features
```

## Typical Usage in a Rails App

Add the following to your `config/database.yml`:

```yml
test:
  database: foo_test
```

becomes:

```yml
test:
  database: foo_test<%=ENV['TEST_ENV_NUMBER']%>
```

Run the following:

```sh
$ rake db:setup # if not already done
$ flatware fan rake db:test:prepare
```

Now you are ready to rock:

```sh
$ flatware rspec && flatware cucumber
```

### Faster Startup With ActiveRecord

Flatware has a couple lifecycle callbacks that you can use to avoid booting your app
over again on every core. One way to take advantage of this via a `spec/flatware_helper.rb` file like so:

```ruby
##
# uncomment if you get a segmentation fault from the "pg" gem
# @see https://github.com/ged/ruby-pg/issues/311#issuecomment-1609970533
# ENV["PGGSSENCMODE"] = "disable"

Flatware.configure do |conf|
  conf.before_fork do
    require 'rails_helper'

    ActiveRecord::Base.connection.disconnect!
  end

  conf.after_fork do |test_env_number|
    config = ActiveRecord::Base.connection_db_config.configuration_hash

    ActiveRecord::Base.establish_connection(
      config.merge(
        database: config.fetch(:database) + test_env_number.to_s
      )
    )
  end
end
```
Now when I run `bundle exec flatware rspec -r ./spec/flatware_helper` My app only boots once, rather than once per core.

## SimpleCov

If you're using SimpleCov, follow [their directions](https://github.com/simplecov-ruby/simplecov#getting-started) to install. When you have it working as desired for serial runs, use `before_fork` to require the file that starts SimpleCov. The ActiveRecord example above does this with `rails_helper`. Two more things have to happen in a parallel run:

- SimpleCov has to start again in each worker after the fork, so that the worker stores its own results.
- The parent process has to wait for every worker to exit before it merges those results. `flatware rspec` exits as soon as the workers run out of specs, but a worker stores its coverage after that, in an `at_exit` hook. If the parent merges first, any worker that hasn't finished is missing from the `Coverage report generated for ...` line, and coverage drops intermittently.

### SimpleCov 1.0 and later

Set `merge_subprocesses`, and SimpleCov starts again in each worker for you. The `rails` profile (`SimpleCov.start "rails"`) already sets it. Otherwise, set it yourself:

```ruby
SimpleCov.start do
  merge_subprocesses true
end
```

Don't also call `SimpleCov.at_fork` in `after_fork`. The second call adds a second suffix to each worker's name in the report, such as `RSpec (subprocess: 1) (subprocess: 1)`.

Then add a [parallel adapter](https://github.com/simplecov-ruby/simplecov/blob/main/docs/Parallelism.md#registering-a-custom-adapter) at the top of `spec/flatware_helper.rb`. It makes the parent process write the report, and it tells SimpleCov how to wait for the workers:

```ruby
require 'simplecov'

class FlatwareAdapter < SimpleCov::ParallelAdapters::Base
  PARENT_PID = Process.pid

  def self.active? = true
  def self.first_worker? = Process.pid == PARENT_PID
  def self.wait_for_siblings = Process.waitall
end

SimpleCov::ParallelAdapters.register FlatwareAdapter
```

Load this file with `-r ./spec/flatware_helper`, as in the ActiveRecord example. Only the parent checks your coverage limits, and it checks them against the merged report.

Run your specs in a git repository that has at least one commit. SimpleCov runs `git` when it writes the report. If that command fails, flatware can report "A worker died!" and exit before the report is complete.

### SimpleCov 0.22

SimpleCov 0.22 has no adapters, and its `enable_for_subprocesses` setting doesn't detect flatware's workers. Use the flatware hooks instead. Flatware keeps only one block for each hook, so if you already have a `before_fork` or `after_fork` block, add these lines to the end of it. If a different file starts SimpleCov, require that file instead of `rails_helper`:

```ruby
Flatware.configure do |conf|
  conf.before_fork do
    require 'rails_helper'

    # at_exit hooks run in reverse order. Register this one after
    # rails_helper loads SimpleCov, so that it runs before the merge.
    parent_pid = Process.pid
    at_exit { Process.waitall if Process.pid == parent_pid }
  end

  conf.after_fork do |test_env_number|
    SimpleCov.at_fork.call(test_env_number)

    # Store this worker's results, but skip its coverage checks. The parent
    # checks the merged report.
    SimpleCov.at_exit do
      SimpleCov.result
      SimpleCov.clear_result
    end
  end
end
```

## Segmentation faults in the PG gem

If you get a segmentation fault on start you may need to add `ENV["PGGSSENCMODE"] = "disable"` to the top of your flatware helper.

## Design Goals

### Maintainable

* Fully test at an integration level. Don't be afraid to change the code. If you
  break it you'll know.
* Couple as loosely as possible, and only to the most stable/public bits of
  Cucumber and RSpec.

### Minimal

* Projects define their own preparation scripts
* Only distribute to local cores (for now)

### Robust

* Depend on a dedicated messaging library
* Be accountable for completed work; provide progress report regardless of
  completing the suite.

## Tinkering

Flatware integration tests use [aruba][a]. In order to get a demo cucumber project you
can make a scenario in `features/flatware.feature` fail and run the test
with `cucumber features/flatware.feature`. Aruba keeps the directory of a failing
scenario and prints its path. CD there and `flatware` will be in your path so you
can tinker away.

## How it works

Flatware relies on a message passing system to enable concurrency. The main process forks a worker for each cpu in the computer. These workers are each given a chunk of the tests to run. The workers report back to the main process about their progress. The main process prints those progress messages. When the last worker is finished the main process prints the results.

## Resources

[a]: https://github.com/cucumber/aruba

## Contributing to Flatware

Do whatever you want. I'd love to help make sure Flatware meets your needs.

## About

[![Hashrocket logo](https://hashrocket.com/hashrocket_logo.svg)](https://hashrocket.com)

Flatware is supported by the team at [Hashrocket](https://hashrocket.com), a multidisciplinary design & development consultancy. If you'd like to [work with us](https://hashrocket.com/contact-us/hire-us) or [join our team](https://hashrocket.com/contact-us/jobs), don't hesitate to get in touch.
