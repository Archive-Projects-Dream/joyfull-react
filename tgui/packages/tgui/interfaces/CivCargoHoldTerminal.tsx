
import {
  Box,
  Button,
  Flex,
  LabeledList,
  NoticeBox,
  ProgressBar,
  Section,
  Stack,
  Tabs,
  Tooltip
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

import { useState } from 'react';
import { useBackend } from '../backend';
import { Window } from '../layouts';


// Main window content.

// [HORIZON-EDIT] outpost-trade
 type ResourceSale = {
  resource_sales?: BooleanLike;
  account?: string;
  account_id?: number;
  balance?: number;
  version?: number;
  has_quote?: BooleanLike;
  total?: number;
  rejected?: number;
  last_sale?: number | null;
  returning?: BooleanLike;
  rows?: { name: string; quantity: number; price: number }[];
};
// [/HORIZON-EDIT]

type Data = ResourceSale & {
  pad: string;
  sending: BooleanLike;
  status_report: string;
  picking: BooleanLike;

  id_inserted: BooleanLike;
  id_bounty_info: string;
  id_bounty_value: number;
  id_bounty_num: number;

  id_bounty_names: string[];
  id_bounty_infos: string[];
  id_bounty_values: number[];

  listBounty: singleBounty[];
  claimed_bounties: number;
};

type singleBounty = {
  name: string;
  description: string;
  reward: number;
  shipped: number;
  claimed: BooleanLike;
  maximum: number;
  priority: BooleanLike;
  unique: BooleanLike;
}


export const CivCargoHoldTerminal = (props) => {
  const { act, data } = useBackend<Data>();
  const { id_inserted } = data;

  const in_text = 'Welcome valued employee.';
  const out_text = 'To begin, insert your ID into the console.';
  const [tab, setTab] = useState('personal');
  const listBounties = data.listBounty || [];
  // [HORIZON-EDIT] outpost-trade
  if (data.resource_sales) {
    return <Window width={580} height={500}><Window.Content scrollable><PersonalBountyBlock /></Window.Content></Window>;
  }
  // [/HORIZON-EDIT]

  return (
    <Window width={580} height={375}>
      <Window.Content scrollable>
        <Flex>
          <Flex.Item grow>
            <Section>

              <Tabs fluid>
                <Tabs.Tab
                  icon="user"
                  onClick={() => setTab('personal')}
                  selected={tab === 'personal'}
                  backgroundColor={tab === 'personal' ? "green" : "default"}
                >
                  Personal Bounties
                </Tabs.Tab>
                <Tabs.Tab
                  icon="space-shuttle"
                  onClick={() => setTab('station')}
                  selected={tab === 'station'}
                  backgroundColor={tab === 'station' ? "brown" : "default"}
                >
                  Station Bounties
                </Tabs.Tab>
              </Tabs>
            </Section>

            <NoticeBox color={!id_inserted ? 'default' : 'blue'}>
              {id_inserted ? in_text : out_text}
            </NoticeBox>

            {tab === 'personal' ?
              <PersonalBountyBlock />
            :
              <GlobalBountyBlock />
            }
          </Flex.Item>
        </Flex>
      </Window.Content>
    </Window>
  );
};

// Block for the personal bounty information.
const PersonalBountyBlock = (props) => {
  const { act, data } = useBackend<Data>();
  const { pad, sending, status_report, id_inserted, id_bounty_info, picking } = data;
  return (
    <>
      <Section
        title="Cargo Pad"
        buttons={
          <>
            <Button
              icon={'sync'}
              tooltip={'Check Contents'}
              // [HORIZON-EDIT] outpost-trade
              disabled={!pad || !id_inserted || !!data.returning}
              onClick={() => act('recalc', { account_id: data.account_id })}
              />
            {/* [/HORIZON-EDIT] */}
            <Button
              icon={sending ? 'times' : 'arrow-up'}
              tooltip={sending ? 'Stop Sending' : 'Send Goods'}
              selected={sending}
              // [HORIZON-EDIT] outpost-trade
              disabled={!pad || !id_inserted || (!!data.resource_sales && (!data.has_quote || !!data.returning))}
              onClick={() => act(sending ? 'stop' : 'send', { account_id: data.account_id, version: data.version })} />
              {/* [/HORIZON-EDIT] */}
            {/* [HORIZON-EDIT] outpost-trade */}
            {!data.resource_sales && <Button
              icon={id_bounty_info ? 'recycle' : 'pen'}
              color={id_bounty_info ? 'green' : 'default'}
              tooltip={id_bounty_info ? 'Replace Bounty' : 'New Bounty'}
              disabled={!id_inserted}
              onClick={() => act('bounty')} />}
            {/* [/HORIZON-EDIT] */}
            {/* [HORIZON-EDIT] outpost-trade */}
            {!data.resource_sales && <Button
              icon={'download'}
              content={'Eject ID'}
              disabled={!id_inserted}
              onClick={() => act('eject')} />}
            {/* [/HORIZON-EDIT] */}
          </>}
        >
        <LabeledList>
          <LabeledList.Item label="Status" color={pad ? 'good' : 'bad'}>
            {pad ? 'Online' : 'Not Found'}
          </LabeledList.Item>
          <LabeledList.Item label="Cargo Report">
            {status_report}
          </LabeledList.Item>
        </LabeledList>
      </Section>
      {/* [HORIZON-EDIT] outpost-trade */}
      {data.resource_sales ? <Section title="Resource appraisal">
        <NoticeBox>{data.account ? `${data.account}: ${data.balance ?? 0} cr` : 'Carry an ID linked to your bank account.'}</NoticeBox>
        {!data.has_quote && <Box>Check contents to appraise the cargo, then send the batch.</Box>}
        {!!data.returning && <Box color="average">Previous batch is returning on the belt.</Box>}
        <LabeledList>{(data.rows ?? []).map((row, index) => <LabeledList.Item key={index} label={`${row.name} ×${row.quantity}`}>{row.price} cr</LabeledList.Item>)}</LabeledList>
        {!!data.has_quote && <Box bold mt={1}>Total: {data.total ?? 0} cr</Box>}
        {!!data.rejected && <Box>{data.rejected} unsupported or locked object(s) will return with their containers.</Box>}
        {data.last_sale != null && <Box color="good" bold mt={1}>Last sale: +{data.last_sale} cr</Box>}
      </Section> : picking ? <BountyPickBox /> : <BountyTextBox />}
      {/* [/HORIZON-EDIT] */}
    </>
  );
};


const BountyTextBox = (props) => {
  const { data } = useBackend<Data>();
  const { id_bounty_info, id_bounty_value, id_bounty_num } = data;
  const na_text = 'N/A, please add a new bounty.';
  return (
    <Section title="Bounty Info">
      <LabeledList>
        <LabeledList.Item label="Description">
          {id_bounty_info ? id_bounty_info : na_text}
        </LabeledList.Item>
        <LabeledList.Item label="Quantity">
          {id_bounty_info ? id_bounty_num : 'N/A'}
        </LabeledList.Item>
        <LabeledList.Item label="Value">
          {id_bounty_info ? id_bounty_value : 'N/A'}
        </LabeledList.Item>
      </LabeledList>
    </Section>
  );
};


const BountyPickBox = (props) => {
  const { act, data } = useBackend<Data>();
  const { id_bounty_names, id_bounty_infos, id_bounty_values } = data;
  return (
    <Section title="Please Select a Bounty:" textAlign="center">
      <Flex width="100%" wrap>
        <Flex.Item shrink={0} grow={0.5}>
          <BountyPickButton
            bounty_name={id_bounty_names[0]}
            bounty_info={id_bounty_infos[0]}
            bounty_value={id_bounty_values[0]}
            pick_value={1}
            act={act}
          />
        </Flex.Item>
        <Flex.Item shrink={0} grow={0.5} px={1}>
          <BountyPickButton
            bounty_name={id_bounty_names[1]}
            bounty_info={id_bounty_infos[1]}
            bounty_value={id_bounty_values[1]}
            pick_value={2}
            act={act}
          />
        </Flex.Item>
        <Flex.Item shrink={0} grow={0.5}>
          <BountyPickButton
            bounty_name={id_bounty_names[2]}
            bounty_info={id_bounty_infos[2]}
            bounty_value={id_bounty_values[2]}
            pick_value={3}
            act={act}
          />
        </Flex.Item>
      </Flex>
    </Section>
  );
};

const BountyPickButton = (props) => {
  return (
    <Button
      fluid
      color="green"
      onClick={() => props.act('pick', { value: props.pick_value })}
      style={{
        display: 'flex',
        textWrap: 'wrap',
        whiteSpace: 'normal',
        paddingLeft: '0',
        paddingRight: '0',
      }}
    >
      <Box>{props.bounty_name}</Box>
      <Box
        textAlign="left"
        color="black"
        backgroundColor="linen"
        lineHeight="1.2em"
        p={1}
      >
        <Box dangerouslySetInnerHTML={{ __html: props.bounty_info }} />
      </Box>
      <Box>Payout: {props.bounty_value} cr</Box>
    </Button>
  );
};

const GlobalBountyBlock = (props) => {
  const { act, data } = useBackend<Data>();
  const {
    listBounty = [],
    sending,
    pad,
    id_inserted,
  } = data;

  const [localBounty, setBountyData] = useState<singleBounty>({
    name: 'n/a',
    description: '',
    reward: 0,
    shipped: 0,
    claimed: false,
    maximum: 0,
    priority: false,
    unique: false,
  });

  const [bountyTab, setBountyTab] = useState(0);

  const safeListBounty = Array.isArray(listBounty) ? listBounty : [];
  return (
    <Stack fill scrollable>
      <Stack.Item
        width="30%"
        >
        <Tabs
          vertical
          fluid
        >
          {safeListBounty.length < 1 ? (
            <Tabs.Tab
            onClick={() => { act('update_list'); setBountyTab(0); }}
            backgroundColor="blue"
            textColor="white"
            width="100%"
            bold
            icon="refresh"
          >
            Update List
          </Tabs.Tab>
          ) : (
            <Tabs.Tab
              textColor="#ffffffe5"
              align="center"
              >
              <Tooltip content="The total number of global bounties will go up by 1 for every 3 completed!">
                <Box className="Marquee">
                  {data.claimed_bounties} bount{data.claimed_bounties === 1 ? "y" : "ies"} served{data.claimed_bounties > 0 ? "!" : "."}
                </Box>
              </Tooltip>
            </Tabs.Tab>
          )}

          <Tabs.Tab
            mt={0.5}
            onClick={() => act('print')}
            backgroundColor="#ffffff70"
            textColor="white"
            width="100%"
            bold
            icon="print"
          >
            Printout List
          </Tabs.Tab>
          {safeListBounty.map((bounty) => (
            <Tabs.Tab
              key={bounty.name}
              pt={0.75}
              pb={0.75}
              mt={0.5}
              width="100%"
              backgroundColor={bounty.priority ? "#cec328a8" : (bounty.unique ? "#00fff270" : "#d1d1d170")}
              textColor="white"
              onClick={() => { setBountyData(bounty); setBountyTab(safeListBounty.indexOf(bounty)); }}
              className="Tab_Flash"
              bold={bountyTab === safeListBounty.indexOf(bounty)}
              icon={bounty.priority ? 'star' : (bounty.unique ? 'gem' : '')}
              selected={bountyTab === safeListBounty.indexOf(bounty)}
            >
              {bounty.name}
            </Tabs.Tab>
          ))}
        </Tabs>
      </Stack.Item>
      <Stack.Item grow>
        {localBounty.reward !== 0 ? (
          <Section
            title={localBounty.name}
            style={{
              textWrap: 'wrap',
              whiteSpace: 'normal',
              paddingLeft: '0',
              paddingRight: '0',
            }}
            >
          <ProgressBar
            value={localBounty.shipped}
            maxValue={localBounty.maximum}
            p={1}
            >
          {localBounty.shipped} / {localBounty.maximum} shipped.
          </ProgressBar>
              <Box
                dangerouslySetInnerHTML={{__html:localBounty.description }}
                p={1}
              />
              <br />
              <Box
                py={1.25}
                pl={2}
                my={0.75}
                style={{
                  borderRadius: '5px',
                  textDecoration: 'underline dotted',
                  textDecorationColor: '#ffffff8e',
                  textDecorationThickness: '2px',
                }}
                backgroundColor="green"
                color="white"
              >
                <Tooltip content={`You'll receive a cut of ${Math.round(localBounty.reward * 0.3)} Credits.`}>
                  <b>Reward:</b> {localBounty.reward} Credits
                </Tooltip>
            </Box>
          <Button
            width="100%"
            icon={sending ? 'times' : 'arrow-up'}
            tooltip={sending ? 'Stop Sending' : 'Send Goods'}
            selected={sending}
            disabled={!pad || !id_inserted}
            onClick={() => { act(sending ? 'stop' : 'send', { global: true}); setBountyTab(0); }}
          >
            Send & Claim
          </Button>
        </Section>
        ) : (
          <NoticeBox
            width="100%">
            Please select a bounty from the list.
          </NoticeBox>
        )}
      </Stack.Item>
    </Stack>
  )
}
