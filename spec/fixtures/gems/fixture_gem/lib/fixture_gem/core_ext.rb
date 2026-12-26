# frozen_string_literal: true

# Core extensions: reopening Ruby's own classes, as hanami-view does. These
# get no pages, nav rows or search entries — the gem does not own them.

# Adds widget conversion to every string.
class String
  # Converts the string to a widget.
  def to_widget
  end

  # A class nested in a core class still sits under it, so it is left out too.
  class WidgetFormat
    def format
    end
  end
end

# Adds widget math.
class Numeric
  # The number of widgets.
  WIDGET_UNIT = 1
end
