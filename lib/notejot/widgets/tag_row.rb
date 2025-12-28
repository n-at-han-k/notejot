# frozen_string_literal: true

require 'gtk4'

module Notejot
  # Custom list box row for displaying tags
  class TagRow < Gtk::ListBoxRow
    type_register

    signal_new('deleted', GLib::Signal::RUN_FIRST, nil, nil, String)
    signal_new('edit-requested', GLib::Signal::RUN_FIRST, nil, nil, String)

    attr_reader :tag_uuid, :name, :display_name
    attr_accessor :editing

    def initialize(color:, name:, count:, icon_name:, tag_uuid:)
      super()

      @color = color
      @name = name
      @display_name = name
      @count = count
      @icon_name = icon_name
      @tag_uuid = tag_uuid
      @editing = false

      setup_ui
    end

    def editing=(value)
      @editing = value
      update_edit_mode
    end

    private

    def setup_ui
      @box = Gtk::Box.new(:horizontal, 8)
      @box.margin_start = 12
      @box.margin_end = 12
      @box.margin_top = 8
      @box.margin_bottom = 8
      set_child(@box)

      # Color indicator
      if @color
        color_area = Gtk::DrawingArea.new
        color_area.content_width = 12
        color_area.content_height = 12
        color_area.valign = :center
        color_area.set_draw_func do |area, cr, w, h|
          r, g, b = parse_color(@color)
          cr.set_source_rgb(r, g, b)
          cr.arc(w / 2.0, h / 2.0, w / 2.0, 0, 2 * Math::PI)
          cr.fill
        end
        @box.append(color_area)
      end

      # Icon
      if @icon_name
        icon = Gtk::Image.new(icon_name: @icon_name, pixel_size: 16)
        icon.valign = :center
        @box.append(icon)
      end

      # Name label
      label = Gtk::Label.new(@name)
      label.hexpand = true
      label.halign = :start
      label.valign = :center
      @box.append(label)

      # Count label
      @count_label = Gtk::Label.new(@count)
      @count_label.add_css_class('dim-label')
      @count_label.valign = :center
      @box.append(@count_label)

      # Edit mode buttons (hidden by default)
      @edit_buttons = Gtk::Box.new(:horizontal, 4)
      @edit_buttons.visible = false
      @edit_buttons.valign = :center

      if user_tag?
        edit_btn = Gtk::Button.new
        edit_btn.icon_name = 'document-edit-symbolic'
        edit_btn.add_css_class('flat')
        edit_btn.add_css_class('circular')
        edit_btn.tooltip_text = 'Edit Tag'
        edit_btn.signal_connect('clicked') { signal_emit('edit-requested', @tag_uuid) }
        @edit_buttons.append(edit_btn)

        delete_btn = Gtk::Button.new
        delete_btn.icon_name = 'user-trash-symbolic'
        delete_btn.add_css_class('flat')
        delete_btn.add_css_class('circular')
        delete_btn.tooltip_text = 'Delete Tag'
        delete_btn.signal_connect('clicked') { signal_emit('deleted', @tag_uuid) }
        @edit_buttons.append(delete_btn)
      end

      @box.append(@edit_buttons)
    end

    def user_tag?
      @tag_uuid && !%w[all pinned deleted].include?(@tag_uuid)
    end

    def update_edit_mode
      @edit_buttons.visible = @editing && user_tag?
      @count_label.visible = !@editing
    end

    def parse_color(hex)
      return [0.5, 0.5, 0.5] unless hex

      hex = hex.delete('#')
      r = hex[0..1].to_i(16) / 255.0
      g = hex[2..3].to_i(16) / 255.0
      b = hex[4..5].to_i(16) / 255.0
      [r, g, b]
    end
  end
end
