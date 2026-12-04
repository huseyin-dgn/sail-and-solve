-- Policy rows are immutable; new versions retain stable SKU identities.
alter table app_private.econ_products drop constraint econ_products_pkey;
alter table app_private.econ_products add primary key(id,policy);
create trigger econ_products_immutable before update or delete on app_private.econ_products for each row execute function app_private.econ_immutable();
