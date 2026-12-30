class ApplicationRecord < ActiveRecord::Base
  self.abstract_class = true

  # The argument for `order` from the parameters `sort` and `order` of a
  # request: a column of the table and asc or desc, nil for anything else.
  def self.sort_order(column, direction)
    column = column.to_s
    return nil unless column_names.include?(column)

    { column => (direction.to_s.casecmp?('desc') ? :desc : :asc) }
  end
end
