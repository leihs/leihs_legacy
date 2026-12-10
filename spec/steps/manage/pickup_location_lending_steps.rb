require_relative '../shared/common_steps'
require_relative '../shared/factory_steps'
require_relative '../shared/login_steps'
require_relative '../shared/personas_dump_steps'

module Manage
  module Spec
    module PickupLocationLendingSteps
      include ::Spec::CommonSteps
      include ::Spec::FactorySteps
      include ::Spec::LoginSteps
      include ::Spec::PersonasDumpSteps

      step 'the current pool has alternative pickup locations enabled' do
        pool = @current_inventory_pool || @inventory_pool
        pool.update!(enable_alternative_pickup_locations: true)
      end

      step 'the customer has an approved reservation for the item ' \
           'with an alternative pickup location' do
        create_approved_pickup_reservation(@item)
      end

      step 'the customer has an approved reservation for the first item ' \
           'with an alternative pickup location' do
        create_approved_pickup_reservation(@item)
      end

      step 'the customer has an approved reservation for the item ' \
           'without an alternative pickup location' do
        pool = @inventory_pool || @current_inventory_pool
        @reservation = FactoryBot.create(
          :reservation,
          status: :approved,
          user: @customer,
          inventory_pool: pool,
          model: @item.model,
          item: @item,
          start_date: Date.today,
          end_date: Date.tomorrow
        )
      end

      def ensure_pickup_location
        pool = @inventory_pool || @current_inventory_pool
        @pickup_location ||= FactoryBot.create(:pickup_location,
                                               inventory_pool: pool,
                                               name: 'Alt Desk')
      end

      def create_open_contract_for_items(items,
                                         pickup_location: false,
                                         start_date: Date.today,
                                         end_date: Date.tomorrow)
        pool = @inventory_pool || @current_inventory_pool
        contract = FactoryBot.create(:open_contract,
                                     user: @customer,
                                     inventory_pool: pool,
                                     start_date: start_date,
                                     end_date: end_date,
                                     items: items)
        if pickup_location
          ensure_pickup_location
          contract.reservations.each do |reservation|
            reservation.update!(pickup_location: @pickup_location)
          end
        end
        contract
      end

      def create_approved_pickup_reservation(item)
        pool = @inventory_pool || @current_inventory_pool
        @pickup_location ||= FactoryBot.create(:pickup_location,
                                               inventory_pool: pool,
                                               name: 'Alt Desk')
        @reservation = FactoryBot.create(
          :reservation,
          status: :approved,
          user: @customer,
          inventory_pool: pool,
          model: item.model,
          item: item,
          pickup_location: @pickup_location,
          start_date: Date.today,
          end_date: Date.tomorrow
        )
      end

      step 'the customer has an approved reservation for the second item ' \
           'without a pickup location starting later' do
        pool = @inventory_pool || @current_inventory_pool
        @warehouse_reservation = FactoryBot.create(
          :reservation,
          status: :approved,
          user: @customer,
          inventory_pool: pool,
          model: @item_2.model,
          item: @item_2,
          start_date: Date.today + 7,
          end_date: Date.today + 8
        )
      end

      step 'the customer has borrowed the item for today' do
        create_open_contract_for_items([@item])
      end

      step 'the customer has borrowed the item for today ' \
           'with an alternative pickup location' do
        create_open_contract_for_items([@item], pickup_location: true)
      end

      step 'the item model is not transportable' do
        @item.model.update!(transportable: false)
      end

      step 'the first item model is not transportable' do
        @item.model.update!(transportable: false)
      end

      step 'I open hand over for the user' do
        visit manage_hand_over_path(@inventory_pool, @customer)
      end

      step 'I open take back for the user' do
        visit manage_take_back_path(@inventory_pool, @customer)
      end

      step 'the pickup location is not shown on the hand over line' do
        within '#lines' do
          expect(page).not_to have_selector('[data-pickup-location]')
        end
      end

      step 'the handed to courier checkbox is not shown on the hand over line' do
        within '#lines' do
          expect(page).not_to have_selector('[data-toggle-courier-to-pickup]')
        end
      end

      step 'the pickup location is shown on the hand over line' do
        within '#lines' do
          expect(page).to have_selector('[data-pickup-location].orange-text',
                                        text: @pickup_location.name)
        end
      end

      step 'the pickup location is shown on the take back line' do
        within '#lines' do
          expect(page).to have_selector('[data-pickup-location].orange-text',
                                        text: @pickup_location.name)
        end
      end

      step 'the handed to courier checkbox is shown on the hand over line' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          expect(page).to have_selector('.line-col.col1of10 [data-toggle-courier-to-pickup]')
          expect(page).not_to have_selector('.line-col.col3of10 [data-toggle-courier-to-pickup]')
        end
      end

      step 'the approved reservation was already handed to the courier' do
        other = FactoryBot.create(:lending_manager,
                                   inventory_pool: @inventory_pool)
        @reservation.update!(
          sent_to_pickup_location_at: 1.day.ago,
          sent_to_pickup_location_by_user_id: other.id
        )
      end

      step 'the handed to courier checkbox is shown but disabled ' \
           'on the hand over line' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          courier = find('[data-toggle-courier-to-pickup]')
          expect(courier).to be_disabled
          expect(courier).to be_checked
        end
      end

      step 'the courier select-all checkbox is disabled' do
        within '#lines' do
          expect(find('[data-select-courier-lines]', visible: true)).to be_disabled
        end
      end

      step 'I check the handed to courier checkbox on the hand over line' do
        within '#lines' do
          find('[data-toggle-courier-to-pickup]').set(true)
        end
        expect(page).to have_selector('[data-toggle-courier-to-pickup]:checked')
      end

      step 'the reservation is marked as sent to the pickup location' do
        expect(@reservation.reload.sent_to_pickup_location_at).to be_present
        expect(@reservation.sent_to_pickup_location_by_user_id)
          .to eq @current_user.id
      end

      step 'the reservation is still approved without a contract' do
        @reservation.reload
        expect(@reservation.status).to eq :approved
        expect(@reservation.contract_id).to be_nil
      end

      step 'the handed to courier checkbox is shown on the take back line' do
        within '#lines' do
          expect(page).to have_selector('[data-toggle-courier-to-main]')
        end
      end

      step 'the handed to courier checkbox is not shown on the take back line' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          expect(page).not_to have_selector('[data-toggle-courier-to-main]')
        end
      end

      step 'the pickup location is not shown on the take back line' do
        within '#lines' do
          expect(page).not_to have_selector('[data-pickup-location]')
        end
      end

      step 'the handed to courier checkbox is shown only on the take back ' \
           'line for the second item' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          expect(page).to have_selector('[data-toggle-courier-to-main]', count: 1)
          second_line = find('.line', text: @item_2.inventory_code)
          expect(second_line).to have_selector('[data-toggle-courier-to-main]')
          first_line = find('.line', text: @item.inventory_code)
          expect(first_line).to have_no_selector('[data-toggle-courier-to-main]')
        end
      end

      step 'the courier select-all checkbox is shown on the take back group' do
        within '#lines' do
          expect(page).to have_selector('[data-select-courier-lines]',
                                        visible: true)
        end
      end

      step 'I check the handed to courier checkbox on the take back line' do
        within '#lines' do
          find('[data-toggle-courier-to-main]').set(true)
        end
        expect(page).to have_selector('[data-toggle-courier-to-main]:checked')
      end

      step 'the reservation is marked as sent back to the main location' do
        reservation = Reservation.signed
          .where(item_id: @item.id, user_id: @customer.id)
          .first
        expect(reservation.sent_back_to_main_location_at).to be_present
        expect(reservation.sent_back_to_main_location_by_user_id)
          .to eq @current_user.id
        @signed_reservation = reservation
      end

      step 'the reservation is still signed and not returned' do
        @signed_reservation.reload
        expect(@signed_reservation.status).to eq :signed
        expect(@signed_reservation.returned_date).to be_nil
      end

      step 'the pickup location and courier checkbox are fully visible ' \
           'on the hand over line' do
        within '#lines' do
          expect(find('[data-pickup-location]')).to be_visible
          expect(find('[data-toggle-courier-to-pickup]')).to be_visible
        end
        overflow = page.evaluate_script(<<~JS)
          (function() {
            var el = document.querySelector('#lines .line[data-line-type="item_line"]');
            if (!el) return false;
            return el.scrollHeight <= el.clientHeight + 1;
          })()
        JS
        expect(overflow).to eq(true)
      end

      step 'two items owned by my inventory pool exist' do
        @item = FactoryBot.create(:item, owner: @inventory_pool)
        @item_2 = FactoryBot.create(:item, owner: @inventory_pool)
      end

      step 'two items of the same model owned by my inventory pool exist' do
        @item = FactoryBot.create(:item, owner: @inventory_pool)
        @item_2 = FactoryBot.create(:item,
                                    owner: @inventory_pool,
                                    model: @item.model)
      end

      step 'the customer has borrowed both items for today' do
        create_open_contract_for_items([@item, @item_2])
      end

      step 'the customer has borrowed both items for today ' \
           'with an alternative pickup location' do
        create_open_contract_for_items([@item, @item_2], pickup_location: true)
      end

      step 'the customer has borrowed both items for today, ' \
           'the second with an alternative pickup location' do
        contract = create_open_contract_for_items([@item, @item_2])
        ensure_pickup_location
        reservation = contract.reservations.find { |r| r.item_id == @item_2.id }
        reservation.update!(pickup_location: @pickup_location)
      end

      step 'the customer has borrowed both items until two days ago ' \
           'with an alternative pickup location' do
        create_open_contract_for_items([@item, @item_2],
                                       pickup_location: true,
                                       start_date: Date.today - 5,
                                       end_date: Date.today - 2)
      end

      step 'the :ordinal overdue reservation was handed back to the courier' do |ordinal|
        item = ordinal == 'first' ? @item : @item_2
        Reservation.signed
          .find_by!(item_id: item.id, user_id: @customer.id)
          .update_columns(sent_back_to_main_location_at: Time.current,
                          sent_back_to_main_location_by_user_id: @current_user.id)
      end

      def take_back_line_for(item)
        expect(page).to have_content('Availability loaded')
        find('#lines .line', text: item.inventory_code)
      end

      step 'the take back line for the :ordinal item shows an overdue problem' do |ordinal|
        line = take_back_line_for(ordinal == 'first' ? @item : @item_2)
        expect(line).to have_selector('.line-info.red')
        expect(line).to have_selector('[data-tooltip-data*="overdue"]')
      end

      step 'the take back line for the :ordinal item shows no overdue problem' do |ordinal|
        line = take_back_line_for(ordinal == 'first' ? @item : @item_2)
        expect(line).to have_no_selector('.line-info.red')
        expect(line).to have_no_selector('[data-tooltip-data*="overdue"]')
      end

      step 'I open the take backs list and search for the customer' do
        visit manage_inventory_pool_visits_path(@inventory_pool, tab: 'take_back')
        fill_in 'list-search', with: @customer.lastname
        @take_back_visit = Visit.take_back.find_by!(user_id: @customer.id,
                                                    inventory_pool_id: @inventory_pool.id)
      end

      def take_back_visit_row
        find("#visits [data-id='#{@take_back_visit.id}']")
      end

      step "the customer's take back is shown as overdue" do
        expect(take_back_visit_row).to have_selector('.line-info.red')
      end

      step "the customer's take back is listed but not shown as overdue" do
        expect(take_back_visit_row).to have_no_selector('.line-info.red')
      end

      step 'I select both take back lines' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          ids = all('[data-id][data-line-type="item_line"]', minimum: 2)
            .map { |el| el['data-id'] }
          ids.each do |id|
            find("[data-id='#{id}'] [data-select-line]").set(true)
          end
        end
        expect(page).to have_selector('[data-select-line]:checked', minimum: 2)
      end

      step 'I check the handed to courier checkbox on the first take back line' do
        within '#lines' do
          first('[data-toggle-courier-to-main]').set(true)
        end
        expect(page).to have_selector('[data-toggle-courier-to-main]:checked',
                                      count: 1, wait: 10)
        expect(page).to have_selector('[data-toggle-courier-to-main]:not(:checked)',
                                      count: 1)
      end

      step 'I check each handed to courier checkbox on the take back lines' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          all('[data-toggle-courier-to-main]', minimum: 2).each do |box|
            line_id = box.find(:xpath, './ancestor::*[@data-id][1]')['data-id']
            box.set(true)
            expect(page).to have_selector(
              "[data-id='#{line_id}'] [data-toggle-courier-to-main]:checked",
              wait: 10
            )
          end
        end
        expect(page).to have_selector('[data-toggle-courier-to-main]:checked',
                                      count: 2, wait: 10)
      end

      step 'I uncheck the handed to courier checkbox on the first take back line' do
        within '#lines' do
          first('[data-toggle-courier-to-main]').set(false)
        end
        expect(page).to have_selector('[data-toggle-courier-to-main]:not(:checked)',
                                      count: 1, wait: 10)
      end

      step 'the courier select-all checkbox is checked' do
        expect(page).to have_selector('[data-select-courier-lines]:checked',
                                      wait: 10)
      end

      step 'the courier select-all checkbox is not checked' do
        expect(page).to have_selector('[data-select-courier-lines]:not(:checked)',
                                      wait: 10)
      end

      step 'I check the courier select-all checkbox for the group' do
        within '#lines' do
          find('[data-select-courier-lines]', visible: true).set(true)
        end
        expect(page).to have_selector('[data-toggle-courier-to-main]:checked',
                                      minimum: 2, wait: 10)
      end

      step 'one of the borrowed reservations was already handed back by someone else' do
        other = FactoryBot.create(:lending_manager,
                                   inventory_pool: @inventory_pool)
        reservation = Reservation.signed.where(user_id: @customer.id).order(:id).first
        @prestamped_at = 2.days.ago.change(usec: 0)
        reservation.update!(
          sent_back_to_main_location_at: @prestamped_at,
          sent_back_to_main_location_by_user_id: other.id
        )
        @prestamped_reservation = reservation
        @prestamped_by_id = other.id
      end

      step 'the already handed reservation keeps its courier stamp' do
        reservation = @prestamped_reservation.reload
        expect(reservation.sent_back_to_main_location_at.to_i).to eq @prestamped_at.to_i
        expect(reservation.sent_back_to_main_location_by_user_id).to eq @prestamped_by_id
      end

      step 'the other reservation is marked as sent back by me' do
        other = nil
        Timeout.timeout(Capybara.default_max_wait_time) do
          loop do
            other = Reservation.signed
              .where(user_id: @customer.id)
              .where.not(id: @prestamped_reservation.id)
              .first
            break if other&.reload&.sent_back_to_main_location_at.present?
            sleep 0.2
          end
        end
        expect(other.sent_back_to_main_location_by_user_id).to eq @current_user.id
        @signed_reservations = Reservation.signed.where(user_id: @customer.id)
      end

      step 'the next courier select-all rejects the first line' do
        expect(page).to have_selector('[data-toggle-courier-to-main]',
                                      minimum: 2, wait: 10)
        page.execute_script(<<~JS)
          (function() {
            var original = App.Reservation.prototype.toggleCourier;
            var inputs = document.querySelectorAll('[data-toggle-courier-to-main]');
            var failingId = inputs[0].closest('[data-id]').getAttribute('data-id');
            App.Reservation.prototype.toggleCourier = function(direction, handed, options) {
              if (String(this.id) === String(failingId)) {
                var deferred = jQuery.Deferred();
                deferred.reject({ responseText: 'forced failure' });
                return deferred.promise();
              }
              return original.call(this, direction, handed, options || {});
            };
          })();
        JS
      end

      step 'I check the courier select-all checkbox despite one failure' do
        within '#lines' do
          find('[data-select-courier-lines]', visible: true).set(true)
        end
      end

      step 'one take-back courier checkbox is checked and one is not' do
        expect(page).to have_selector('[data-toggle-courier-to-main]:checked',
                                      count: 1, wait: 10)
        expect(page).to have_selector('[data-toggle-courier-to-main]:not(:checked)',
                                      count: 1)
      end

      step 'exactly one reservation is marked as sent back to the main location' do
        sent = []
        Timeout.timeout(Capybara.default_max_wait_time) do
          loop do
            sent = Reservation.signed.where(user_id: @customer.id).select do |reservation|
              reservation.reload.sent_back_to_main_location_at.present?
            end
            break if sent.count == 1
            sleep 0.2
          end
        end
        expect(sent.count).to eq 1
        expect(sent.first.sent_back_to_main_location_by_user_id).to eq @current_user.id
        @signed_reservations = Reservation.signed.where(user_id: @customer.id)
      end

      step 'only the first reservation is marked as sent back to the main location' do
        first_line_id = page.evaluate_script(<<~JS)
          document.querySelector('[data-toggle-courier-to-main]:checked')
            .closest('[data-id]').getAttribute('data-id')
        JS
        sent = []
        Timeout.timeout(Capybara.default_max_wait_time) do
          loop do
            reservations = Reservation.signed.where(user_id: @customer.id)
            sent = reservations.select do |reservation|
              reservation.reload.sent_back_to_main_location_at.present?
            end
            break if sent.count == 1
            sleep 0.2
          end
        end
        expect(sent.count).to eq 1
        expect(sent.first.id.to_s).to eq first_line_id.to_s
        expect(sent.first.sent_back_to_main_location_by_user_id)
          .to eq @current_user.id
        @signed_reservations = Reservation.signed.where(user_id: @customer.id)
      end

      step 'the courier select-all checkbox is shown for the group ' \
           'with the pickup location' do
        within '#lines' do
          container = find('[data-toggle-courier-to-pickup]')
            .find(:xpath, './ancestor::*[@data-selected-lines-container][1]')
          expect(container).to have_selector('[data-select-courier-lines]',
                                             visible: true)
        end
      end

      step 'the courier select-all checkbox is not shown for the group ' \
           'without a pickup location' do
        within '#lines' do
          expect(page).to have_selector('[data-selected-lines-container]',
                                        minimum: 2)
          warehouse = find(:xpath,
                           './/*[@data-selected-lines-container]' \
                           '[not(.//*[@data-toggle-courier-to-pickup])]')
          expect(warehouse).to have_no_selector('[data-select-courier-lines]',
                                                visible: true)
        end
      end

      step 'both reservations are marked as sent back to the main location' do
        reservations = nil
        Timeout.timeout(Capybara.default_max_wait_time) do
          loop do
            reservations = Reservation.signed.where(user_id: @customer.id)
            break if reservations.count == 2 &&
              reservations.all? { |r| r.reload.sent_back_to_main_location_at.present? }
            sleep 0.2
          end
        end
        expect(reservations.count).to eq 2
        reservations.each do |reservation|
          expect(reservation.sent_back_to_main_location_by_user_id)
            .to eq @current_user.id
        end
        @signed_reservations = reservations
      end

      step 'both reservations are still signed and not returned' do
        @signed_reservations.each do |reservation|
          reservation.reload
          expect(reservation.status).to eq :signed
          expect(reservation.returned_date).to be_nil
        end
      end

      step 'the customer has approved reservations for both items ' \
           'with an alternative pickup location' do
        @reservation = create_approved_pickup_reservation(@item)
        first_reservation = @reservation
        @reservation_2 = create_approved_pickup_reservation(@item_2)
        # create_approved_pickup_reservation assigns @reservation; restore the first
        @reservation = first_reservation
      end

      step 'the customer has approved reservations for both items ' \
           'with different alternative pickup locations' do
        pool = @inventory_pool || @current_inventory_pool
        @pickup_location = FactoryBot.create(:pickup_location,
                                             inventory_pool: pool,
                                             name: 'AE Pickup1')
        @pickup_location_2 = FactoryBot.create(:pickup_location,
                                               inventory_pool: pool,
                                               name: 'AE Pickup 2')
        @reservation = FactoryBot.create(
          :reservation,
          status: :approved,
          user: @customer,
          inventory_pool: pool,
          model: @item.model,
          item: @item,
          pickup_location: @pickup_location,
          start_date: Date.today,
          end_date: Date.tomorrow
        )
        @reservation_2 = FactoryBot.create(
          :reservation,
          status: :approved,
          user: @customer,
          inventory_pool: pool,
          model: @item_2.model,
          item: @item_2,
          pickup_location: @pickup_location_2,
          start_date: Date.today,
          end_date: Date.tomorrow
        )
      end

      step 'the second item model has three non-adjacent unavailable ' \
           'periods within the reservation range' do
        pool = @inventory_pool || @current_inventory_pool
        start_date = pool.next_open_date(Date.today)
        end_date = start_date
        14.times { end_date = pool.next_open_date(end_date + 1.day) }

        [@reservation, @reservation_2].each do |reservation|
          reservation.update!(start_date: start_date, end_date: end_date)
        end

        open_days = []
        day = start_date
        while day <= end_date
          open_days << day if pool.open_on?(day)
          day += 1.day
        end
        # Pick three non-adjacent open days inside the range (skip first/last)
        inner = open_days[1...-1]
        @unavailable_conflict_days = [inner[1], inner[3], inner[5]]
        expect(@unavailable_conflict_days.compact.uniq.size).to eq(3)

        other_customer = FactoryBot.create(:customer, inventory_pool: pool)
        @unavailable_conflict_days.each do |conflict_day|
          FactoryBot.create(
            :reservation,
            status: :approved,
            user: other_customer,
            inventory_pool: pool,
            model: @item_2.model,
            start_date: conflict_day,
            end_date: conflict_day
          )
        end
      end

      step 'the pickup location and courier are shown only on the hand over ' \
           'line for the second item' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          expect(page).to have_selector('[data-pickup-location]', count: 1)
          expect(page).to have_selector('[data-toggle-courier-to-pickup]', count: 1)

          first_line = find(".line[data-id='#{@reservation.id}']")
          expect(first_line).to have_no_selector('[data-pickup-location]')
          expect(first_line).to have_no_selector('[data-toggle-courier-to-pickup]')

          second_line = find(".line[data-id='#{@reservation_2.id}']")
          expect(second_line).to have_selector(
            '[data-pickup-location].orange-text',
            text: @pickup_location.name
          )
          expect(second_line).to have_selector('[data-toggle-courier-to-pickup]')
        end
      end

      step 'I select both hand over lines' do
        expect(page).to have_content('Availability loaded')
        within '#lines' do
          ids = all('[data-id][data-line-type="item_line"]', minimum: 2)
            .map { |el| el['data-id'] }
          ids.each do |id|
            find("[data-id='#{id}'] [data-select-line]").set(true)
          end
        end
        expect(page).to have_selector('[data-select-line]:checked', minimum: 2)
        expect(find('#line-selection-counter')).to have_text('2')
      end

      step 'I open Edit Selection' do
        find('[data-selection-multibutton] .dropdown-toggle').click
        find(
          "[data-selection-multibutton] [data-edit-lines='selected-lines']",
          text: _('Edit Selection')
        ).click
        expect(page).to have_selector('.modal #booking-calendar-lines', wait: 10)
        expect(page).to have_selector('.modal .fc-day-content', wait: 10)
        page.execute_script(<<~JS)
          var lines = document.querySelector('.modal #booking-calendar-lines');
          if (lines) { lines.scrollIntoView({ block: 'end', behavior: 'instant' }); }
        JS
      end

      step 'the pickup location is shown only for the transportable model ' \
           'in the edit reservation dialog' do
        within '.modal #booking-calendar-lines' do
          expect(page).to have_selector('[data-pickup-location]', count: 1)

          non_transportable = find('.line.row', text: @item.model.name)
          expect(non_transportable).to have_no_selector('[data-pickup-location]')

          transportable = find('.line.row', text: @item_2.model.name)
          pickup = transportable.find('[data-pickup-location]')
          expect(pickup).to be_visible
          expect(pickup[:class]).to include('orange-text')
          expect(pickup.text.strip)
            .to eq "#{_('Pickup location')}: #{@pickup_location.name}"

          font_weight = page.evaluate_script(<<~JS)
            window.getComputedStyle(
              document.querySelector(
                '.modal #booking-calendar-lines [data-pickup-location]'
              )
            ).fontWeight
          JS
          expect(font_weight.to_i).to be >= 700
        end
      end

      step 'three unavailable date ranges are shown for the transportable ' \
           'model in the edit reservation dialog' do
        within '.modal #booking-calendar-lines' do
          transportable = find('.line.row', text: @item_2.model.name)
          expect(transportable).to have_css(
            '.col4of10.line-col strong.darkred-text',
            count: 3
          )
          @unavailable_conflict_days.each do |day|
            formatted = page.evaluate_script(
              "moment('#{day.iso8601}').format(i18n.date.L)"
            )
            expect(transportable).to have_css(
              'strong.darkred-text',
              text: "#{formatted}-#{formatted}"
            )
          end
        end
      end

      step 'I open the edit reservation dialog for the line' do
        within '#lines' do
          find('.multibutton .button[data-edit-lines]', text: _('Change entry')).click
        end
        expect(page).to have_selector('.modal #booking-calendar-lines', wait: 10)
        expect(page).to have_selector('.modal .fc-day-content', wait: 10)
      end

      step 'the pickup location is shown under the model in the edit reservation dialog' do
        within '.modal #booking-calendar-lines' do
          row = find('.line.row', match: :first)
          model_col = row.find('.col5of10.line-col')
          expect(model_col).to have_css('strong', text: @reservation.model.name)
          pickup = model_col.find('[data-pickup-location]')
          expect(pickup).to be_visible
          expect(pickup[:class]).to include('orange-text')
          expect(pickup.text.strip).to eq "#{_('Pickup location')}: #{@pickup_location.name}"
        end
      end

      step 'the pickup location is not shown in the edit reservation dialog' do
        within '.modal #booking-calendar-lines' do
          expect(page).not_to have_selector('[data-pickup-location]')
        end
      end

      step 'the edit reservation dialog shows a separate row ' \
           'for each pickup location' do
        within '.modal #booking-calendar-lines' do
          expect(page).to have_selector('.line.row', count: 2)
          expect(page).to have_selector(
            '[data-pickup-location].orange-text',
            text: @pickup_location.name
          )
          expect(page).to have_selector(
            '[data-pickup-location].orange-text',
            text: @pickup_location_2.name
          )
        end
      end
    end
  end
end

RSpec.configure do |config|
  config.include Manage::Spec::PickupLocationLendingSteps,
                 manage_pickup_location_lending: true
end
