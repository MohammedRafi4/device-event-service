# syntax=docker/dockerfile:1

# ---- build stage ----------------------------------------------------------------------------
FROM maven:3.9.9-eclipse-temurin-17 AS build
WORKDIR /build
# resolve dependencies in their own layer so code changes don't re-download them
COPY pom.xml .
RUN mvn -B -q dependency:go-offline
COPY src ./src
# tests run in CI (mvn verify); the image build only packages
RUN mvn -B -q -DskipTests package

# ---- runtime stage --------------------------------------------------------------------------
FROM eclipse-temurin:17-jre-jammy
RUN groupadd --system app && useradd --system --gid app --no-create-home app
WORKDIR /app
COPY --from=build /build/target/device-event-service-*.jar app.jar
USER app

ENV SPRING_PROFILES_ACTIVE=prod \
    JAVA_OPTS="-XX:MaxRAMPercentage=75 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=40s --retries=3 \
  CMD curl -fsS http://localhost:8080/actuator/health/liveness || exit 1

# exec so the JVM is PID 1 and receives SIGTERM for graceful shutdown
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar app.jar"]
