import {
  Box,
  Button,
  Flex,
  NoticeBox,
  Section,
  Stack,
} from 'tgui-core/components';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';

type ViolenceGear = {
  name: string;
  cost: number;
  category: string;
};

type ViolenceCategory = {
  name: string;
  gear: ViolenceGear[];
};

type ViolenceShopData = {
  money: number;
  loadout: ViolenceGear[];
  categories: ViolenceCategory[];
};

export const ViolenceShop = (_props, context) => {
  const { act, data } = useBackend<ViolenceShopData>();
  const { money, loadout, categories } = data;

  const totalLoadoutCost = loadout.reduce(
    (sum, item) => sum + item.cost,
    0,
  );

  return (
    <Window title="Насилие — Закупка" width={920} height={680}>
      <Window.Content>
        <Stack vertical fill>
          <Stack.Item>
            <Section>
              <Flex align="center" justify="space-between">
                <Flex.Item>
                  <Box as="span" style={{ fontSize: '24px', color: '#9f9' }}>
                    Баланс: {money}₽
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Box as="span" style={{ fontSize: '14px', color: '#ada' }}>
                    В разгрузке: {loadout.length} предмет(ов) на {totalLoadoutCost}₽
                  </Box>
                </Flex.Item>
                <Flex.Item>
                  <Button
                    color="green"
                    fontSize="20px"
                    icon="rocket"
                    onClick={() => act('join')}
                  >
                    ПОГНАЛИ!
                  </Button>
                </Flex.Item>
              </Flex>
            </Section>
          </Stack.Item>
          <Stack.Item grow>
            <Stack fill>
              <Stack.Item grow basis={70}>
                <Section title="Магазин" fill scrollable>
                  <Stack wrap>
                    {categories.map((category) => (
                      <Stack.Item key={category.name} basis="240px" grow>
                        <Section title={category.name}>
                          {category.gear.map((item) => {
                            const canAfford = item.cost <= money;
                            return (
                              <Box key={item.name} mb={1}>
                                <Button
                                  fluid
                                  color={canAfford ? 'default' : 'gray'}
                                  disabled={!canAfford}
                                  onClick={() =>
                                    act('buy', { name: item.name })
                                  }
                                >
                                  <Flex align="center" justify="space-between">
                                    <Flex.Item
                                      style={{
                                        fontWeight: 'bold',
                                        textTransform: 'uppercase',
                                      }}
                                    >
                                      {item.name}
                                    </Flex.Item>
                                    <Flex.Item>{item.cost}₽</Flex.Item>
                                  </Flex>
                                </Button>
                              </Box>
                            );
                          })}
                        </Section>
                      </Stack.Item>
                    ))}
                  </Stack>
                </Section>
              </Stack.Item>
              <Stack.Item basis={28}>
                <Section title="Разгрузка" fill scrollable>
                  {loadout.length === 0 ? (
                    <NoticeBox info>
                      Купи что-нибудь, чтобы увидеть это здесь.
                    </NoticeBox>
                  ) : (
                    loadout.map((item, index) => (
                      <Box key={`${item.name}-${index}`} mb={1}>
                        <Flex align="center" justify="space-between" gap={1}>
                          <Flex.Item
                            grow
                            style={{
                              fontWeight: 'bold',
                              textTransform: 'uppercase',
                            }}
                          >
                            {item.name}
                          </Flex.Item>
                          <Flex.Item>{item.cost}₽</Flex.Item>
                          <Flex.Item>
                            <Button
                              icon="xmark"
                              color="red"
                              tooltip="Убрать из корзины"
                              onClick={() =>
                                act('remove_from_loadout', { name: item.name })
                              }
                            />
                          </Flex.Item>
                        </Flex>
                      </Box>
                    ))
                  )}
                </Section>
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
      </Window.Content>
    </Window>
  );
};
