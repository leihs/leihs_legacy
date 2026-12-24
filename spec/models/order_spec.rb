require 'rails_helper'

describe Order do
  context 'delegation whose delegated user is no longer a member' do
    before :example do
      @inventory_pool = FactoryBot.create(:inventory_pool)
      @delegation = FactoryBot.create(:delegation)
      FactoryBot.create(:access_right,
                        user: @delegation,
                        inventory_pool: @inventory_pool,
                        role: :customer)
      @user = FactoryBot.create(:customer, inventory_pool: @inventory_pool)
      @delegation.delegated_users << @user
    end

    def remove_member
      ActiveRecord::Base.connection.execute <<~SQL
        DELETE FROM delegations_direct_users
        WHERE delegation_id = '#{@delegation.id}' AND user_id = '#{@user.id}'
      SQL
    end

    it 'order can be rejected' do
      order = FactoryBot.create(:order,
                                state: :submitted,
                                user: @delegation,
                                inventory_pool: @inventory_pool)
      reservation = FactoryBot.create(:reservation,
                                      status: :submitted,
                                      user: @delegation,
                                      delegated_user: @user,
                                      order: order,
                                      inventory_pool: @inventory_pool)
      remove_member
      manager = FactoryBot.create(:group_manager, inventory_pool: @inventory_pool)

      expect(order.reload.reject('no longer member', manager)).to be true
      expect(order.reload.state).to eq 'rejected'
      expect(reservation.reload.status).to eq :rejected
    end

    it 'items of an open contract can be taken back' do
      contract = FactoryBot.create(:open_contract,
                                   user: @delegation,
                                   contact_person: @user,
                                   inventory_pool: @inventory_pool)
      remove_member

      ActiveRecord::Base.transaction do
        contract.reservations.each do |line|
          expect(line.update(returned_date: Time.zone.today, status: :closed))
            .to be true
        end
        contract.update!(state: :closed)
      end
      expect(contract.reload.state).to eq 'closed'
    end
  end
end
