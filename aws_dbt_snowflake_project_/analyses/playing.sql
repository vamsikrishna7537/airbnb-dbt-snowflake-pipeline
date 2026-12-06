SELECT * FROM {{ ref('bronze_bookings') }}
LIMIT 20