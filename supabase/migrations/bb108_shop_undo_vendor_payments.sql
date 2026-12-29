-- BB-108: undo recorded shop vendor payments atomically.
-- Deletes only the given payment rows owned by p_user_id and subtracts each undone
-- amount from its bill's paid_amount (paid_amount can include money paid at purchase
-- time that has no payment row, so it is never re-summed from payment rows).
-- Safe to repeat: a payment that is already gone is skipped and nothing is subtracted twice.
-- Concurrent calls lock the payment rows, so only one call can undo a given payment.
create or replace function public.shop_undo_vendor_payments(p_user_id uuid, p_payment_ids uuid[])
returns jsonb
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
  pay record;
  bill record;
  v_new_paid numeric;
  v_status text;
  v_count integer := 0;
  v_amount numeric := 0;
  v_requested integer := 0;
  v_bills jsonb := '[]'::jsonb;
  v_ids uuid[];
begin
  if p_user_id is null then
    raise exception 'p_user_id is required';
  end if;
  select coalesce(array_agg(distinct x), '{}'::uuid[]) into v_ids
    from unnest(coalesce(p_payment_ids, '{}'::uuid[])) as x
   where x is not null;
  v_requested := coalesce(array_length(v_ids, 1), 0);
  if v_requested = 0 then
    return jsonb_build_object('ok', true, 'undone_count', 0, 'undone_amount', 0, 'already_undone', true, 'requested', 0, 'bills', v_bills);
  end if;
  if v_requested > 200 then
    raise exception 'Too many payments in one undo';
  end if;

  -- Lock in a fixed order so concurrent undos cannot deadlock.
  for pay in
    select id, purchase_id, amount, merchant
      from public.shop_vendor_payments
     where user_id = p_user_id and id = any(v_ids)
     order by id
       for update
  loop
    delete from public.shop_vendor_payments
     where id = pay.id and user_id = p_user_id;

    if pay.purchase_id is not null then
      select id, total_amount, paid_amount, payment_status, deleted_at
        into bill
        from public.shop_purchases
       where id = pay.purchase_id and user_id = p_user_id
         for update;
      if found then
        -- Also adjust a soft-deleted bill, so restoring it later shows the undone payment as due again.
        v_new_paid := greatest(0, round(coalesce(bill.paid_amount, 0) - coalesce(pay.amount, 0), 2));
        if v_new_paid >= coalesce(bill.total_amount, 0) - 0.005 then
          v_status := 'paid';
        elsif v_new_paid <= 0.005 then
          v_status := 'pending';
          v_new_paid := 0;
        else
          v_status := 'partial';
        end if;
        update public.shop_purchases
           set paid_amount = v_new_paid, payment_status = v_status
         where id = bill.id and user_id = p_user_id;
        v_bills := v_bills || jsonb_build_object(
          'purchase_id', bill.id,
          'paid_amount', v_new_paid,
          'payment_status', v_status,
          'due', greatest(0, round(coalesce(bill.total_amount, 0) - v_new_paid, 2)),
          'bill_deleted', bill.deleted_at is not null
        );
      end if;
    end if;

    v_count := v_count + 1;
    v_amount := v_amount + coalesce(pay.amount, 0);
  end loop;

  return jsonb_build_object(
    'ok', true,
    'undone_count', v_count,
    'undone_amount', round(v_amount, 2),
    'already_undone', v_count = 0,
    'requested', v_requested,
    'bills', v_bills
  );
end;
$$;

revoke all on function public.shop_undo_vendor_payments(uuid, uuid[]) from public;
revoke all on function public.shop_undo_vendor_payments(uuid, uuid[]) from anon;
revoke all on function public.shop_undo_vendor_payments(uuid, uuid[]) from authenticated;
grant execute on function public.shop_undo_vendor_payments(uuid, uuid[]) to service_role;
