# frozen_string_literal: true

require 'rake'

desc 'Run the application'
task :run do
  sh 'ruby bin/notejot'
end

desc 'Install dependencies'
task :install do
  sh 'bundle install'
end

desc 'Run tests'
task :test do
  sh 'bundle exec rspec' if File.exist?('spec')
end

desc 'Default task'
task default: :run
