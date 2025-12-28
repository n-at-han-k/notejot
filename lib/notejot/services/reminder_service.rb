# frozen_string_literal: true

require_relative '../settings/settings_manager'

module Notejot
  # Service for handling reminders and notifications
  class ReminderService
    def initialize(application)
      @application = application
      @settings = SettingsManager.instance
      @timer_id = nil
      @last_streak_date = nil
      @last_sched_date = nil
    end

    def start
      return if @timer_id

      # Check every 30 seconds
      @timer_id = GLib::Timeout.add_seconds(30) do
        tick
        true # Continue the timer
      end
    end

    def stop
      return unless @timer_id

      GLib::Source.remove(@timer_id)
      @timer_id = nil
    end

    private

    def tick
      check_streak_reminder
      check_scheduling_reminder
    end

    def check_streak_reminder
      return unless @settings.streak_enabled?

      h, m = parse_time(@settings.streak_time)
      return unless h && m

      now = Time.now
      today = now.strftime('%Y-%m-%d')

      # Only once per day
      return if @last_streak_date == today

      if matches_time?(now, h, m)
        send_notification(
          'streak-reminder',
          'Keep your streak going',
          "It's time to write today. Tap to add a new entry."
        )
        @last_streak_date = today
      end
    end

    def check_scheduling_reminder
      return unless @settings.scheduling_enabled?

      h, m = parse_time(@settings.scheduling_time)
      return unless h && m

      days = @settings.scheduling_days_of_week
      return if days.empty?

      now = Time.now
      today = now.strftime('%Y-%m-%d')

      # Only once per day
      return if @last_sched_date == today

      # Check if today is a scheduled day (Ruby: 0=Sun, 1=Mon, etc.)
      # Convert to GLib convention (1=Mon, 7=Sun)
      dow = now.wday
      dow = 7 if dow.zero? # Convert Sunday from 0 to 7
      return unless days.include?(dow)

      if matches_time?(now, h, m)
        send_notification(
          'schedule-reminder',
          'Time to write',
          'Your scheduled reminder is here. Tap to add a new entry.'
        )
        @last_sched_date = today
      end
    end

    def parse_time(time_str)
      return [nil, nil] unless time_str

      parts = time_str.strip.split(':')
      return [nil, nil] unless parts.length == 2

      h = parts[0].to_i
      m = parts[1].to_i

      return [nil, nil] if h < 0 || h > 23 || m < 0 || m > 59

      [h, m]
    end

    def matches_time?(now, hour, minute)
      now.hour == hour && now.min == minute
    end

    def send_notification(id, title, body)
      notification = Gio::Notification.new(title)
      notification.body = body
      notification.set_default_action('app.new-entry')
      notification.add_button('New Entry', 'app.new-entry')

      icon = Gio::ThemedIcon.new('appointment-new-symbolic')
      notification.icon = icon

      @application.send_notification(id, notification)
    rescue StandardError => e
      warn "Failed to send notification: #{e.message}"
    end
  end
end
