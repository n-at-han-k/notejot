# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'singleton'

module Notejot
  # Manages user preferences and settings persistence
  class SettingsManager
    include Singleton

    attr_reader :scheduling_enabled, :scheduling_time, :scheduling_days,
                :streak_enabled, :streak_time,
                :insights_card_enabled, :places_card_enabled, :tag_order,
                :sync_enabled, :sync_folder_path

    def initialize
      setup_defaults
      setup_path
      load_settings
      @callbacks = { changed: [] }
    end

    def on_changed(&block)
      @callbacks[:changed] << block
    end

    # Scheduling getters
    def scheduling_enabled?
      @scheduling_enabled
    end

    def scheduling_days_of_week
      @scheduling_days.dup
    end

    # Streak getters
    def streak_enabled?
      @streak_enabled
    end

    # Sidebar getters
    def insights_card_enabled?
      @insights_card_enabled
    end

    def places_card_enabled?
      @places_card_enabled
    end

    # Sync getters
    def sync_enabled?
      @sync_enabled
    end

    # Scheduling setters
    def scheduling_enabled=(enabled)
      return if @scheduling_enabled == enabled

      @scheduling_enabled = enabled
      save_settings
    end

    def scheduling_time=(time)
      normalized = normalize_time(time, @scheduling_time)
      return if @scheduling_time == normalized

      @scheduling_time = normalized
      save_settings
    end

    def scheduling_days=(days)
      sanitized = sanitize_days(days)
      return if @scheduling_days == sanitized

      @scheduling_days = sanitized
      save_settings
    end

    # Streak setters
    def streak_enabled=(enabled)
      return if @streak_enabled == enabled

      @streak_enabled = enabled
      save_settings
    end

    def streak_time=(time)
      normalized = normalize_time(time, @streak_time)
      return if @streak_time == normalized

      @streak_time = normalized
      save_settings
    end

    # Sidebar setters
    def insights_card_enabled=(enabled)
      return if @insights_card_enabled == enabled

      @insights_card_enabled = enabled
      save_settings
    end

    def places_card_enabled=(enabled)
      return if @places_card_enabled == enabled

      @places_card_enabled = enabled
      save_settings
    end

    def tag_order=(order)
      @tag_order = order
      save_settings
    end

    # Sync setters
    def sync_enabled=(enabled)
      return if @sync_enabled == enabled

      @sync_enabled = enabled
      save_settings
    end

    def sync_folder_path=(path)
      normalized = path&.strip || ''
      return if @sync_folder_path == normalized

      @sync_folder_path = normalized
      save_settings
    end

    # Batch updates
    def update_scheduling(enabled:, time:, days:)
      @scheduling_enabled = enabled
      @scheduling_time = normalize_time(time, @scheduling_time)
      @scheduling_days = sanitize_days(days)
      save_settings
    end

    def update_streak(enabled:, time:)
      @streak_enabled = enabled
      @streak_time = normalize_time(time, @streak_time)
      save_settings
    end

    private

    def setup_defaults
      @scheduling_enabled = false
      @scheduling_time = '09:00'
      @scheduling_days = []

      @streak_enabled = false
      @streak_time = '20:00'

      @insights_card_enabled = true
      @places_card_enabled = true
      @tag_order = []

      @sync_enabled = false
      @sync_folder_path = ''
    end

    def setup_path
      data_dir = ENV['XDG_DATA_HOME'] || File.join(Dir.home, '.local', 'share')
      app_dir = File.join(data_dir, 'io.github.lainsce.Notejot')
      FileUtils.mkdir_p(app_dir)
      @settings_path = File.join(app_dir, 'settings.json')
    end

    def load_settings
      return unless File.exist?(@settings_path)

      data = JSON.parse(File.read(@settings_path))

      if data['scheduling']
        sched = data['scheduling']
        @scheduling_enabled = sched['enabled'] if sched.key?('enabled')
        @scheduling_time = normalize_time(sched['time'], @scheduling_time) if sched['time']
        @scheduling_days = sanitize_days(sched['days_of_week']) if sched['days_of_week']
      end

      if data['streak']
        streak = data['streak']
        @streak_enabled = streak['enabled'] if streak.key?('enabled')
        @streak_time = normalize_time(streak['time'], @streak_time) if streak['time']
      end

      if data['sidebar']
        sidebar = data['sidebar']
        @insights_card_enabled = sidebar['insights_card_enabled'] if sidebar.key?('insights_card_enabled')
        @places_card_enabled = sidebar['places_card_enabled'] if sidebar.key?('places_card_enabled')
        @tag_order = sidebar['tag_order'] if sidebar['tag_order']
      end

      if data['sync']
        sync = data['sync']
        @sync_enabled = sync['enabled'] if sync.key?('enabled')
        @sync_folder_path = sync['folder_path'] || '' if sync.key?('folder_path')
      end
    rescue StandardError => e
      warn "Failed to load settings: #{e.message}"
    end

    def save_settings
      data = {
        'version' => 1,
        'scheduling' => {
          'enabled' => @scheduling_enabled,
          'time' => @scheduling_time,
          'days_of_week' => @scheduling_days
        },
        'streak' => {
          'enabled' => @streak_enabled,
          'time' => @streak_time
        },
        'sidebar' => {
          'insights_card_enabled' => @insights_card_enabled,
          'places_card_enabled' => @places_card_enabled,
          'tag_order' => @tag_order
        },
        'sync' => {
          'enabled' => @sync_enabled,
          'folder_path' => @sync_folder_path
        }
      }

      File.write(@settings_path, JSON.pretty_generate(data))
      notify_changed
    rescue StandardError => e
      warn "Failed to save settings: #{e.message}"
    end

    def normalize_time(time, fallback)
      return fallback unless time

      parts = time.strip.split(':')
      return fallback unless parts.length == 2

      h = parts[0].to_i
      m = parts[1].to_i

      return fallback if h < 0 || h > 23 || m < 0 || m > 59

      format('%02d:%02d', h, m)
    end

    def sanitize_days(days)
      return [] unless days

      days.select { |d| d >= 1 && d <= 7 }.uniq.sort
    end

    def notify_changed
      @callbacks[:changed].each(&:call)
    end
  end
end
