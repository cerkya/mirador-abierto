FROM debian:bookworm-slim AS data
RUN apt-get update \
  && apt-get install -y --no-install-recommends osmium-tool curl ca-certificates python3 \
  && rm -rf /var/lib/apt/lists/*
WORKDIR /data
COPY latest_gtfs.py /latest_gtfs.py
ARG GTFS_URL=
ARG BBOX=-74.25,4.35,-73.97,4.85
RUN url="${GTFS_URL:-$(python3 /latest_gtfs.py)}" \
  && curl -fsSL --retry 3 -o gtfs.zip "$url" \
  && python3 /latest_gtfs.py --check gtfs.zip \
  && curl -fsSL --retry 3 -o colombia.osm.pbf https://download.geofabrik.de/south-america/colombia-latest.osm.pbf \
  && osmium extract --bbox "$BBOX" --strategy complete_ways -o bogota.osm.pbf colombia.osm.pbf \
  && rm colombia.osm.pbf

FROM opentripplanner/opentripplanner:2.10.0 AS graph
COPY --from=data /data/gtfs.zip /data/bogota.osm.pbf /var/opentripplanner/
COPY build-config.json /var/opentripplanner/
ARG BUILD_HEAP=7g
ENV JAVA_TOOL_OPTIONS=-Xmx${BUILD_HEAP}
RUN /docker-entrypoint.sh --build --save \
  && rm /var/opentripplanner/gtfs.zip /var/opentripplanner/bogota.osm.pbf

FROM opentripplanner/opentripplanner:2.10.0
COPY --from=graph /var/opentripplanner/ /var/opentripplanner/
COPY router-config.json /var/opentripplanner/
ENV JAVA_TOOL_OPTIONS=-Xmx3g
EXPOSE 8080
CMD ["--load", "--serve"]
