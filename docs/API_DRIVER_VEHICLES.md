# Driver Vehicles API (One-to-Many)

One **Driver** can have many **Vehicles** (rides). The driver is identified from the current auth session.

---

## Add Vehicle (Add Ride)

**Endpoint:** `POST /driver/vehicles`

**Headers:**
```
Content-Type: application/json
```
(Include session cookie or Authorization header as per your auth setup)

**Request body:**
```json
{
  "carName": "Toyota Corolla",
  "yearOfManufacture": 2020,
  "registrationNumber": "ABC-1234"
}
```

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| carName | string | yes | Display name of the car |
| yearOfManufacture | integer | yes | Year the car was manufactured (1900–current year) |
| registrationNumber | string | yes | Vehicle registration/license plate number |
| images | file[] | no | Car pictures (max 5); multipart form field `images` |

**With images:** use `multipart/form-data`; fields `carName`, `yearOfManufacture`, `registrationNumber` plus multiple `images` files.

**Success response (201 Created or 200 OK):**
```json
{
  "data": {
    "vehicle": {
      "id": 1,
      "carName": "Toyota Corolla",
      "yearOfManufacture": 2020,
      "registrationNumber": "ABC-1234",
      "driverId": 42,
      "imageUrls": ["/uploads/vehicles/uuid_car.jpg"]
    }
  }
}
```

**Error response (4xx/5xx):**
```json
{
  "message": "Error description"
}
```

---

## Get My Vehicles

**Endpoint:** `GET /driver/vehicles`

Returns all vehicles for the currently authenticated driver (one-to-many).

**Success response (200 OK):**
```json
{
  "data": {
    "vehicles": [
      {
        "id": 1,
        "carName": "Toyota Corolla",
        "yearOfManufacture": 2020,
        "registrationNumber": "ABC-1234",
        "driverId": 42
      }
    ]
  }
}
```

---

## One-to-Many Schema (Backend)

**Example JPA entities (Java/Spring):**

```java
@Entity
@Table(name = "drivers")
public class Driver {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    // ... other driver fields

    @OneToMany(mappedBy = "driver", cascade = CascadeType.ALL, orphanRemoval = true)
    private List<Vehicle> vehicles = new ArrayList<>();
}

@Entity
@Table(name = "vehicles")
public class Vehicle {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String carName;
    private Integer yearOfManufacture;
    private String registrationNumber;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "driver_id", nullable = false)
    private Driver driver;
}
```

**Example DB table:**
```sql
CREATE TABLE vehicles (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    car_name VARCHAR(255) NOT NULL,
    year_of_manufacture INT NOT NULL,
    registration_number VARCHAR(50) NOT NULL,
    driver_id BIGINT NOT NULL,
    FOREIGN KEY (driver_id) REFERENCES drivers(id)
);
```
