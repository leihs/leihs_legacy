require 'rails_helper'

describe Visit do
  before :example do
    @inventory_pool = FactoryBot.create(:inventory_pool)
    items = Array.new(2) { FactoryBot.create(:item, owner: @inventory_pool) }
    contract = FactoryBot.create(:open_contract,
                                  inventory_pool: @inventory_pool,
                                  items: items,
                                  start_date: 5.days.ago.to_date,
                                  end_date: 2.days.ago.to_date)
    @reservations = contract.reservations.to_a
  end

  def send_back(reservations)
    reservations.each do |r|
      r.update_columns(sent_back_to_main_location_at: 1.day.ago)
    end
  end

  describe '.take_back_overdue' do
    it 'includes an overdue take back not sent back by courier' do
      expect(Visit.take_back_overdue.count).to eq 1
    end

    it 'includes an overdue take back partly sent back by courier' do
      send_back(@reservations.first(1))
      expect(Visit.take_back_overdue.count).to eq 1
    end

    it 'excludes an overdue take back fully sent back by courier' do
      send_back(@reservations)
      expect(Visit.take_back_overdue.count).to eq 0
      expect(Visit.take_back.count).to eq 1
    end
  end
end
